#!/usr/bin/env bash
# 手工构建 Android APK（无 Gradle / 无 Android Studio）
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"

# 工具链定位：优先环境变量 ANDROID_TOOLCHAIN，回退到作者本机布局 ../.toolchain
if [ -n "${ANDROID_TOOLCHAIN:-}" ]; then
  TC="$ANDROID_TOOLCHAIN"
elif [ -d "$HERE/../../.toolchain" ]; then
  TC="$(cd "$HERE/../../.toolchain" && pwd)"
else
  cat <<'EOF'
未找到 Android 工具链。

请安装 JDK 17 + Android SDK build-tools/platform，然后设置环境变量：

    export ANDROID_TOOLCHAIN=/path/to/toolchain

该目录（含子目录亦可）需要能 find 到这些文件：
    aapt2(.exe)  zipalign(.exe)  android.jar  d8.jar  apksigner.jar
    java  javac  keytool

示例（Linux/macOS，假设已装 Android SDK）：
    export ANDROID_TOOLCHAIN=$HOME/Android/Sdk
EOF
  exit 1
fi

cd "$HERE"

# 单一真实来源：网页版在仓库根目录，构建前同步进 assets
if [ -f "$HERE/../index.html" ]; then
  mkdir -p assets
  cp "$HERE/../index.html" assets/index.html
  echo "== 已同步 ../index.html -> assets/index.html =="
fi

# 路径转换：Git Bash 下 cygpath 把 /c/... 转成 C:/...（java 只认后者）；
# Linux/macOS 无 cygpath，原样返回。
W() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1"
  else
    printf '%s' "$1"
  fi
}

echo "== 定位工具链 =="
# 兼容两种布局：Windows 的 *.exe 与 Linux 的无后缀可执行文件。
# 命中顺序：先 .exe（Windows / git-bash 交叉工具链），再同名无后缀（Linux SDK）。
pick() {
  local n="$1" hit
  hit=$(find "$TC" -name "$n.exe" 2>/dev/null | head -1)
  [ -n "$hit" ] || hit=$(find "$TC" -name "$n" 2>/dev/null | head -1)
  printf '%s' "$hit"
}

# python 解释器：Linux 某些镜像只有 python3
PY=$(command -v python3 || command -v python || true)
[ -n "$PY" ] || { echo "缺失工具: python3"; exit 1; }

AAPT2=$(pick aapt2)
ZIPALIGN=$(pick zipalign)
ANDROID_JAR=$(pick android.jar)
D8_JAR=$(pick d8.jar)
SIGNER_JAR=$(pick apksigner.jar)
JAVA=$(pick java)
JAVAC=$(pick javac)
KEYTOOL=$(pick keytool)

for v in AAPT2 ZIPALIGN ANDROID_JAR D8_JAR SIGNER_JAR JAVA JAVAC KEYTOOL; do
  eval "p=\$$v"
  [ -n "$p" ] || { echo "缺失工具: $v"; exit 1; }
  echo "  $v = $p"
done

echo "== 清理 =="
rm -rf build
mkdir -p build/gen build/classes build/dex

echo "== 1/6 aapt2 compile 资源 =="
"$AAPT2" compile --dir res -o build/res.zip

# 版本号唯一来源：AndroidManifest.xml
VC=$(grep -oE 'android:versionCode="[0-9]+"' AndroidManifest.xml | grep -oE '[0-9]+' | head -1)
VN=$(grep -oE 'android:versionName="[^"]+"' AndroidManifest.xml | sed 's/.*="//; s/"$//' | head -1)
VC=${VC:-1}; VN=${VN:-1.0}
echo "  versionCode=$VC  versionName=$VN"

echo "== 2/6 aapt2 link -> base.apk =="
"$AAPT2" link \
  -o build/base.apk \
  -I "$(W "$ANDROID_JAR")" \
  --manifest AndroidManifest.xml \
  -A assets \
  --java build/gen \
  --min-sdk-version 24 \
  --target-sdk-version 34 \
  --version-code "$VC" \
  --version-name "$VN" \
  build/res.zip

echo "== 3/6 javac =="
find build/gen src -name '*.java' > build/sources.txt
"$JAVAC" -encoding UTF-8 -nowarn -source 8 -target 8 \
  -classpath "$(W "$ANDROID_JAR")" \
  -d build/classes \
  @build/sources.txt

echo "== 4/6 d8 -> classes.dex =="
CLASSES=$(find build/classes -name '*.class')
"$JAVA" -Xmx1024m -cp "$(W "$D8_JAR")" com.android.tools.r8.D8 \
  --release --min-api 24 --lib "$(W "$ANDROID_JAR")" \
  --output build/dex $CLASSES
ls -la build/dex/

echo "== 5/6 合并 dex + zipalign =="
"$PY" - <<'PY'
import zipfile, shutil
shutil.copy('build/base.apk', 'build/withdex.apk')
with zipfile.ZipFile('build/withdex.apk', 'a', zipfile.ZIP_DEFLATED) as z:
    z.write('build/dex/classes.dex', 'classes.dex')
print('  classes.dex 已并入')
PY
"$ZIPALIGN" -f -p 4 build/withdex.apk build/aligned.apk

echo "== 6/6 签名 =="
# 密码可由环境变量覆盖；CI 用 Secrets 注入，避免把正式签名口令写死在脚本里。
KS_PASS="${YISHUN_KS_PASS:-yishun2026}"
KS_ALIAS="${YISHUN_KS_ALIAS:-yishun}"
# 钥匙路径可外部指定（本地放在仓库外、CI 从 Secrets 还原），
# 这样多个构建目录共用同一把钥匙，不会各自生成导致覆盖安装失败。
KS_FILE="${YISHUN_KS:-keystore.jks}"

if [ ! -f "$KS_FILE" ]; then
  if [ -n "${YISHUN_KS_B64:-}" ]; then
    echo "  从 YISHUN_KS_B64 还原 $KS_FILE"
    printf '%s' "$YISHUN_KS_B64" | base64 -d > "$KS_FILE"
  else
    echo "  未提供 keystore，生成调试签名（跨构建不可覆盖安装）"
    echo "  ⚠️ 这把钥匙只此一份，丢了就无法再升级覆盖安装，请自行备份。"
    "$KEYTOOL" -genkeypair -v -keystore "$KS_FILE" -alias "$KS_ALIAS" \
      -keyalg RSA -keysize 2048 -validity 10000 \
      -storepass "$KS_PASS" -keypass "$KS_PASS" \
      -dname "CN=Haomao, OU=Mobile, O=Haomao, L=Wuhan, ST=Hubei, C=CN" 2>&1 | tail -2
  fi
fi

"$JAVA" -jar "$(W "$SIGNER_JAR")" sign \
  --ks "$KS_FILE" --ks-key-alias "$KS_ALIAS" \
  --ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" \
  --out build/yishun.apk \
  build/aligned.apk

echo "== 校验 =="
"$JAVA" -jar "$(W "$SIGNER_JAR")" verify --print-certs build/yishun.apk | head -8
ls -la build/yishun.apk
echo "BUILD OK"
