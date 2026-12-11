# 网页游戏 iOS 套壳（xtool · 未签名 IPA）

把 `大富翁游戏.html` 这类单文件网页游戏装进一个 SwiftUI + WKWebView 的原生壳里，用 [xtool](https://xtool.sh) 在 Linux / WSL 上直接编译成 iOS 二进制，产出**未签名 IPA**，最后在手机上用轻松签（eSign）自签安装。

## 目录结构

单层平铺，全部文件都在仓库根目录 —— 这样在 GitHub 网页上就能直接建文件、传文件，不需要装 git。

```
Package.swift            工程定义（target 指向 "."，资源是 index.html）
xtool.yml                bundleID / product / Info.plist / 图标
Info.plist               横竖屏、全屏、状态栏、ATS
index.html               你的大富翁游戏（1.5MB，Three.js 内联）
AppIcon.png              1024x1024 图标
WebGameShellApp.swift    @main
ContentView.swift        界面 + 返回键 + 错误重试
WebViewStore.swift       WKWebView 封装、加载逻辑、UA 伪装
LocalStorageShim.swift   file:// 下的 localStorage 兼容层
.github/workflows/build-ipa.yml   Actions：出未签名 IPA
```

## 一、游戏文件（已内置）

你的 `大富翁游戏.html`（1.5MB，Three.js 内嵌、无外部依赖）已经重命名为根目录的 `index.html`，开箱可直接编译。

- 想换版本：直接覆盖这个 `index.html`。
- 想保留原文件名：改 `WebViewStore.swift` 里 `GameConfig.localEntry`。
- 想改成远程网址加载：`GameConfig.remoteURL` 填 `https://...`，本地资源就不参与。

其他开关都在 `GameConfig` 里：`userAgent`（伪装 UA）、`showBackButton`（左上角返回键）。

## 二、改应用身份

- `xtool.yml` 的 `bundleID`：签名前唯一标识，随便起，比如 `com.yourname.monopoly`。
- `Info.plist` 的 `CFBundleDisplayName`：桌面显示的名字。
- 自定义图标：放一张 1024×1024 PNG 到 `Resources/AppIcon.png`，把 `xtool.yml` 里 `iconPath` 那行注释打开。

> 注意：xtool 在**签名安装**时会给 bundleID 自动加前缀（如 `XTL-1234.com.yourname.monopoly`），这是免费账号的限制，不用管，也不影响你走轻松签。

## 三、出 IPA（推荐：GitHub Actions，零配置）

工作流已经改成跑在 **macOS runner** 上，Xcode 和 iOS SDK 都是机器自带的，**不需要下载 Xcode.xip、不需要任何 secret、不需要本机装 Swift 和环境**。

其实就四步：

1. 在 GitHub 新建一个空仓库（公开最省事，私有也行，免费额度够用）。
2. 把本目录内容推上去：
   ```bash
   cd WebGameShell
   git init && git add -A && git commit -m "web game shell"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
   不想用命令行也行：在仓库页面 `Add file → Upload files`，把解压后的全部文件（含 `.github` 目录）拖进去。
3. 仓库页面 `Actions → Build unsigned IPA → Run workflow`。
4. 跑完（约 3–5 分钟）在本次运行的 **Artifacts** 里下载 `unsigned-ipa`，解压得到 `WebGameShell-unsigned.ipa`。

## 四、备选路线（想省时间或不想用 macOS）

### A. 本机 Linux / WSL2

前提是自己准备齐全：Swift 6.x 工具链、xtool、Darwin SDK（从 `Xcode.xip` 里抽，需要登 Apple 账号下几个 GB 的文件）。

```bash
xtool setup        # 指向 Xcode_27.1.xip，装完 swift sdk list 能看到 darwin
bash scripts/build-unsigned-ipa.sh
# 产物：out/WebGameShell-unsigned.ipa
```

手动等价命令：

```bash
xtool dev build --configuration release --ipa
# 未签名的 .app 在 ./xtool/WebGameShell.app，IPA 在项目根或 ./xtool 下
```

`--ipa` 只打包不签名，产物的 `appleDevelopmentSigned` 是 `false`，正是轻松签要喂的东西。

### B. Linux runner + 自备 SDK

把 `.github/workflows/optional/build-ipa-linux.yml` 移到 `.github/workflows/` 下、删掉 `build-ipa.yml`，然后：

```bash
cd ~/.swiftpm/swift-sdks && tar -czf darwin.artifactbundle.tar.gz darwin.artifactbundle
```

把这个包传到自己的私有 Release / 网盘，直链填进仓库 secret `DARWIN_SDK_URL`。

## 五、手机上用轻松签装

1. IPA 传手机（AirDrop / 微信文件传输 / iCloud 都行）。
2. 轻松签里先导入证书：`.p12` 证书 + `.mobileprovision` 描述文件（免费 Apple ID 也行，需先在 Apple 那边注册设备 UDID）。
3. 导入 IPA → 签名 → 安装，装完信任描述文件即可打开。
4. 免费证书 7 天到期，到期重签一次；付费开发者账号 1 年。

## 六、几个容易踩的坑

- **file:// 下 localStorage 会抛异常**：套壳时已加兼容层，存档写进 `UserDefaults`，重开 App 还在。如果游戏用的是 IndexedDB，那套兼容层不覆盖，建议改走远程网址加载。
- **WebGL 性能**：WKWebView 支持 WebGL2，但比 Safari 略保守。游戏原本的「iPhone 显存降级」逻辑保留着就够用；真机上卡再考虑把棋盘渲染降到低精度。
- **全屏/横屏**：`Info.plist` 三个方向都开了，`UIRequiresFullScreen` 打开，转屏不会重排到半屏。
- **别把签名塞进 CI**：证书、描述文件、UDID 都要账号交互，放 Actions 里是纯增风险。CI 只做编译和打包。
- **上架不是这条路**：WebView 套壳游戏过 App Store 审核风险很高（Guideline 4.2），这条链路只适合自己装、发给朋友自签。