# 一瞬 · Yishun

> 一个把七套色彩风格做进 WebView 的相机。**网页版双击即用，安卓版 37 KB，手写打包、零 Gradle。**

> **English** — A lightweight camera that bakes seven film looks into a WebView. `index.html` is a dependency-free single file; the Android build is a 37 KB WebView shell packaged by hand with `aapt2/javac/d8/apksigner` (no Gradle, no Android Studio). Full-res stills via `ImageCapture.takePhoto()` — 13.5 MP measured. **[Download APK](https://github.com/ace-cat/yishun/releases/latest)** · [中文说明](#这是什么)

[![Release](https://img.shields.io/github/v/release/ace-cat/yishun?color=e20612)](https://github.com/ace-cat/yishun/releases/latest)
[![build](https://github.com/ace-cat/yishun/actions/workflows/build.yml/badge.svg)](https://github.com/ace-cat/yishun/actions/workflows/build.yml)
[![License](https://img.shields.io/github/license/ace-cat/yishun)](LICENSE)
[![APK Size](https://img.shields.io/badge/APK-37%20KB-e20612)](https://github.com/ace-cat/yishun/releases/latest)

**[⬇ 下载 APK](https://github.com/ace-cat/yishun/releases/latest)** · 或直接用浏览器打开 `index.html`

![七档风格对比](docs/looks7.jpg)

<sub>真机实拍（POCO F2 Pro / IMX686，全分辨率 13.5 MP）：从左到右 传奇 CCD · 当代经典 · 黑白胶片 · 哈苏色彩 · 蔡司德味 · 富士正片 · 柯达胶片。同一工位、同一机位，只换风格档。</sub>

---

## 这是什么

一个轻量的相机 App。核心只有两件事：**取景时实时套色彩风格，按快门时输出全分辨率照片。**

- **网页版**：`index.html` 单文件，不依赖任何框架和 CDN，浏览器直接打开就能用。
- **安卓版**：一个 WebView 壳 + 同一份 HTML，约 37 KB。用 `aapt2 / javac / d8 / apksigner` 手写脚本打包，不需要 Android Studio。

出片上限取决于设备：实测 POCO F2 Pro（IMX686）可出 **2940×4600 = 13.5 MP**。

## 七套风格

| 风格 | 取向 | 关键手法 |
|---|---|---|
| **传奇 CCD** | 暖、浓、微颗粒，像老 CCD 的厚实感 | 强对比 + 红提蓝压 + 颗粒 0.20 |
| **当代经典** | 中性偏淡，接近相机直出 | 轻抬黑、饱和略降 |
| **黑白胶片** | 银盐颗粒与红滤镜权重 | 单色 + 高对比 + 颗粒 0.30 |
| **哈苏色彩** | 通透、克制、暗部有细节 | **不推饱和**（sat 1.00）+ 抬黑保阴影 |
| **蔡司德味** | 硬微反差、浓郁、暗部冷青 | 强 S 曲线 + 红压蓝提 + 分色调暗部 |
| **富士正片** | 杂志灰调、天空发青、肤色褪色 | **饱和砍到 0.78**（全档最低）+ 暗部青高光暖 |
| **柯达胶片** | 奶油高光、暖肤色、暗部不死黑 | 最低对比 0.92 + **抬黑最多 0.040** + 高光暖 |

![七档参数对比](docs/looks7-offline.jpg)

<sub>同一张原图逐档过 LUT。场景是受控测试图：天空渐变（看高光是否发灰）、肤色球（看肤色往哪偏）、草地（看绿色是否变墨绿）、底部灰阶与黑白场（看抬黑与反差）。<br>**这张图只反映参数差异，不掺构图与曝光变化**——所以七档之间的色偏是可以直接比较的。（上面那张实拍图里，每档的自动曝光会各自浮动一点，色偏会被稀释。）</sub>

后四档不只是"调了下参数"——它们用了一条独立的**分色调（split toning）**通道，见下。

## 用法

### 网页版

直接用浏览器打开 `index.html`。需要 `https://` 或 `localhost` 才能拿到摄像头权限（`file://` 下部分浏览器会拒绝）。

深链参数：

```
?look=ccd|classic|mono|hassel|zeiss|fuji|kodak    指定风格
?debug=1                              屏幕打印流尺寸与帧率
?autoshot=1                           进入后自动拍一张
```

### 安卓版

**[下载最新 APK](https://github.com/ace-cat/yishun/releases/latest)** → 传到手机点击安装（`minSdk 24`）。

或自行构建：

```bash
# 需要 JDK 17 + Android SDK（build-tools 35 / platform 35）
export ANDROID_TOOLCHAIN=/path/to/your/sdk
cd android
./build.sh          # 产出 build/yishun.apk
```

脚本会自动定位工具链、从 `AndroidManifest.xml` 读取版本号、把根目录的 `index.html` 同步进 `assets/`。

### 关于签名（踩过的坑，务必看）

**首次构建会自动生成一把钥匙** `keystore.jks`（已在 `.gitignore` 中排除）。

> ⚠️ **这把钥匙只此一份，丢了就再也签不出能覆盖安装的新版。** 请立刻备份到仓库外。

更隐蔽的坑：如果你在**两个不同的构建目录**各跑一次 `build.sh`，两边都会各自生成一把钥匙，产出的 APK 签名不同 —— 老用户升级时会撞上 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`，只能先卸载（运行时权限、设置全部丢失）。

所以钥匙要**固定在仓库外的一个位置**，每次构建指过去：

```bash
export YISHUN_KS=/path/to/yishun-release.jks   # 不指定则用当前目录的 keystore.jks
./build.sh
```

口令与别名同样可覆盖：`YISHUN_KS_PASS` / `YISHUN_KS_ALIAS`。
CI 用 `YISHUN_KS_B64` 从 Secrets 还原成文件，指向同一把钥匙。

`build.sh` 同时支持 Windows（Git Bash）与 Linux/macOS：路径转换会判断有没有 `cygpath`，工具查找先试 `*.exe` 再试无后缀。

### 自动构建

仓库带两条 GitHub Actions：

| workflow | 触发 | 做了什么 |
|---|---|---|
| `build.yml` | push 到 `main` / PR | 构建 APK 并留成 artifact（30 天），确认打包链路没坏 |
| `release.yml` | 推 `v*` tag 或手动填 tag | 构建并把 `Yishun-<versionName>.apk` 传到该 Release |

CI 的签名密钥从 Secrets 读（`ANDROID_KEYSTORE_B64` / `ANDROID_KEYSTORE_PASS` / `ANDROID_KEY_ALIAS`）。
没配 Secret 时 `build.yml` 会退化成临时调试签名（跨构建无法覆盖安装），而 `release.yml` **直接失败**——不会拿临时签名发正式包。

Runner 上不用 `find` 去 SDK 里瞎撞：workflow 会把 `aapt2 / zipalign / d8.jar / apksigner.jar / android.jar / java / javac / keytool` 软链进一个干净目录，让 `build.sh` 的按名查找必然命中唯一文件。

`minSdk 24` / `targetSdk 34`。

## 技术要点

### 色彩管线

整条链路是**查表**，不是每像素跑数学：每档风格预生成 3 张 256 项 LUT。

```
线性对比 → 柔和 S 曲线 → 抬黑 → 分通道增益 → 饱和度 → 分色调
```

**分色调**是关键的一层：按亮度给暗部和高光分别套独立的通道偏移，权重用幂函数使偏移集中在两端、中间调基本不动。

```js
ws = (1 - t) ** 1.35    // 暗部权重
wh = t ** 2.0           // 高光权重，更集中
```

预计算成 3 张 256 项 `Float32Array`，运行期每像素只多 3 次索引 + 3 次乘法。实测带与不带分色调，预览帧率从 **14.6 → 14.2 fps**，掉幅可忽略。

这也是为什么哈苏能"暗部通透而高光不灰"、蔡司能"暗部冷青而高光通透"、富士能"天空冷而人脸暖"、柯达能"暗部不死黑而高光奶油"——单靠全局对比和饱和度做不到。

**一个实测教训**：富士第一版把整体白平衡压向蓝（`bGain 1.038`），结果整片连同高光一起发青，像受潮的相纸。正确做法是**整体保持中性、冷暖全交给分色调**——让 sh/hi 两个方向拉出负斜率，才有了"暗部青、高光暖"的分离感。灰阶探针的 B−R 从全程 +3~+10 变成 +7 → −7，这才对。

### 出片用全分辨率静态拍照，不是视频帧

视频流分辨率远低于传感器能力（实测视频流 2.8 MP，传感器 12.6 MP）。按快门时走 `ImageCapture.takePhoto()` 拿全尺寸静态帧，再套 LUT：

```js
new ImageCapture(track).takePhoto() → createImageBitmap() → 套色 → JPEG
```

12.7 MP 全流程约 **2.5 秒**（有遮罩）。`takePhoto` 失败会自动退回视频帧，保证出得来片。

### 预览清晰度

画布必须按**设备像素比**建立，否则会被 DPR 拉伸显示 —— 393 px 的画布放到 1080 px 宽的屏上，必然糊：

```js
var k = Math.min(window.devicePixelRatio, PREVIEW_MAX / Math.max(sw, sh));
```

`PREVIEW_MAX = 1280` 是清晰度与帧率的调参旋钮，嫌卡就降到 1024。

## 踩过的坑（反直觉，值得一看）

**1. `getUserMedia` 的宽高要"反着写"**

想要竖流 `1440×1920`，必须写横尺寸：

```js
// ✗ 这样写，WebView 返回的是横流 1920×1440
width: { ideal: 1440 }, height: { ideal: 1920 }

// ✓ 这样写才拿到 1440×1920 竖流
width: { ideal: 1920 }, height: { ideal: 1440 }
```

写成竖尺寸会导致竖取景只能从横流里裁中间一条，**视野白丢 55%**，等效放大 2.2 倍，画面发糊。

**2. 取景与出片必须共用同一个方向变量**

出片路径一度自己重新推断旋转角度，结果取景正了、出片却是歪的。现在两条路径统一走 `camRot`。

**3. `pm clear` 会连运行时权限一起清**

清数据验证默认值后画面全黑，因为 CAMERA 权限被一并撤销，要补 `pm grant`。

**4. 手工打包的细节**

- `javac` 默认按平台编码读源码，中文注释会炸 → 必须 `-encoding UTF-8`
- `d8` / `apksigner` 的 `.bat` 包装在 Git Bash 里行为异常 → 直接 `java -cp d8.jar` / `java -jar apksigner.jar`

## 目录结构

```
.
├─ index.html                    网页版（单文件，也是安卓版的源）
├─ .github/
│  ├─ workflows/build.yml        push 即构建，产物留 artifact
│  ├─ workflows/release.yml      推 v* tag 自动构建并发布 Release
│  └─ ISSUE_TEMPLATE/            问题表单 / 功能建议表单
├─ android/
│  ├─ build.sh                   手写打包脚本（无 Gradle，兼容 Windows 与 Linux）
│  ├─ AndroidManifest.xml
│  ├─ assets/index.html          构建时从根目录同步
│  ├─ assets/probe.html          摄像头能力探测页（查真实可用分辨率）
│  ├─ res/
│  └─ src/com/haomao/yishun/MainActivity.java
├─ tools/magisk-adb-unlock/      【可选】MIUI 解锁 adb 安装/输入的 Magisk 模块
└─ docs/
```

`tools/magisk-adb-unlock/` 与相机功能**无关**，是给 MIUI 用户的配套工具：某些小米机型限制 `adb install` 与 `input` 注入，该模块在开机时写入对应系统属性。非 MIUI 用户请忽略。

## 已知限制

- 只做了后置主摄，**不支持多摄并发融合**（Android 上第三方应用基本拿不到，且并发多摄普遍被限期到 ≤1080p，不如单摄高分辨率）
- 无防抖、无多帧降噪，暗光噪点会明显
- 网页版在 iOS Safari 上 `ImageCapture` 不可用，会退回视频帧出片

## 免责声明

本项目是**个人技术练习**，与 Leica、Hasselblad、Zeiss 均**无任何关联**，未获其授权或背书。

画面水印中的 "LEICA MOMENT" 仅作视觉风格致敬，不代表任何官方产品。相关商标归各自权利人所有。若权利人认为不妥，请提 issue，会立即修改。

## License

[MIT](LICENSE)
