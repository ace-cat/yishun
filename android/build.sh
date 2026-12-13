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

W() { cygpath -m "$1"; }   # git-bash 路径 -> Windows 友好的 C:/...

echo "== 定位工具链 =="
AAPT2=$(find "$TC" -name 'aapt2.exe' | head -1)
ZIPALIGN=$(find "$TC" -name 'zipalign.exe' | head -1)
ANDROID_JAR=$(find "$TC" -name 'android.jar' | head -1)
D8_JAR=$(find "$TC" -name 'd8.jar' | head -1)
SIGNER_JAR=$(find "$TC" -name 'apksigner.jar' | head -1)
JAVA=$(find "$TC" -name 'java.exe' -path '*bin*' | head -1)
JAVAC=$(find "$TC" -name 'javac.exe' | head -1)
KEYTOOL=$(find "$TC" -name 'keytool.exe' | head -1)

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
python - <<'PY'
import zipfile, shutil, os
shutil.copy('build/base.apk', 'build/withdex.apk')
with zipfile.ZipFile('build/withdex.apk', 'a', zipfile.ZIP_DEFLATED) as z:
    z.write('build/dex/classes.dex', 'classes.dex')
print('  classes.dex 已并入')
PY
"$ZIPALIGN" -f -p 4 build/withdex.apk build/aligned.apk

echo "== 6/6 签名 =="
if [ ! -f keystore.jks ]; then
  "$KEYTOOL" -genkeypair -v -keystore keystore.jks -alias yishun \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass yishun2026 -keypass yishun2026 \
    -dname "CN=Haomao, OU=Mobile, O=Haomao, L=Wuhan, ST=Hubei, C=CN" 2>&1 | tail -2
fi

"$JAVA" -jar "$(W "$SIGNER_JAR")" sign \
  --ks keystore.jks --ks-key-alias yishun \
  --ks-pass pass:yishun2026 --key-pass pass:yishun2026 \
  --out build/yishun.apk \
  build/aligned.apk

echo "== 校验 =="
"$JAVA" -jar "$(W "$SIGNER_JAR")" verify --print-certs build/yishun.apk | head -8
ls -la build/yishun.apk
echo "BUILD OK"
