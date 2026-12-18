# Mof Music iOS 工程

这是一个真工程，不是假包。里面是原生 Swift 代码，打开就是全屏网页版 Mof Music。

App 打开后加载在线版：https://mmmmmof.us.ci/

所以真站更新了，App 里马上就是新的。不用重新打包，也不用重新签名。

## 现在为什么还没有 .ipa 文件

编 iOS App 必须用苹果的 iOS SDK。这个 SDK 只能从苹果官方拿：要么在 Mac 上装 Xcode，要么用自己的 Apple ID 去苹果开发者网站下载 Xcode。

我这台机器是 Linux，没有 Xcode，也没有 iOS SDK。网上来路不明的 SDK 镜像不能用，那种包不干净，也说不清里面有什么。

所以现在先把能直接编译的工程备好。下面三条路，选一条就能编出真的未签名 .ipa，再用自己的 Apple ID 签名装到手机上。

## 三条打包路子

### 路子一：推到 GitHub，云端自动编（不用 Mac）

1. 注册一个 GitHub 账号（免费）。
2. 新建一个公开仓库（Public）。公开仓库用 macOS 机器编译是免费的。
3. 把这个文件夹里的全部文件推到仓库里。注意 `.github` 文件夹也要推上去，它是隐藏文件夹，别漏。
4. 打开仓库页上方的 Actions，点 Build unsigned IPA，再点 Run workflow。
5. 等几分钟跑完，点进那次运行记录，最下面 Artifacts 里下载 MofMusic-unsigned-ipa，解压就是 `MofMusic-unsigned.ipa`。

仓库里已经带好了自动编译的配置（`.github/workflows/build-ipa.yml`），推上去就能跑，不用再改。

### 路子二：有 Mac，直接跑脚本

1. Mac 上装好 Xcode（App Store 里免费下）。
2. 打开终端，进到这个文件夹。
3. 跑：`./build-ipa.sh`
4. 同一文件夹里会生成 `MofMusic-unsigned.ipa`。

也可以直接用 Xcode 打开 `MofMusic.xcodeproj` 看代码。

### 路子三：下载 Xcode 文件后，在 Linux 上用 xtool 编

这条最折腾，一般不推荐，前两条够用了。大概步骤：

1. 用自己的 Apple ID 登录苹果开发者网站（developer.apple.com）的下载页。
2. 下载 Xcode 的 `.xip` 文件（好几个 GB）。
3. 把 `.xip` 文件给到我这边，我用 xtool 从里面提取 iOS SDK，再在这台 Linux 上编译这个工程，编出未签名 .ipa。

注意：只要 `.xip` 文件，不要把 Apple ID 密码发到聊天里。密码谁都不要给。

## 拿到 .ipa 后怎么签名安装

编出来的 .ipa 是未签名的，手机不能直接装。要用自己的 Apple ID 签一下，常用三个工具，选一个就行：

- AltStore
- SideStore
- Sideloadly

大概做法：电脑上装好工具，连上手机，选这个 .ipa，填自己的 Apple ID，它会签名并装到手机上。具体按钮每个工具不一样，照它自己的说明走。

要知道的几件事：

- 免费 Apple ID 签的，7 天就过期。过期后 App 打不开，要重新刷新签名（工具一般能自动刷新，要电脑和手机在同一个 Wi-Fi）。
- 付费开发者账号（每年 99 美元）签的，1 年才过期。
- 签名用的 Apple ID 密码，只填在签名工具里。不要发到聊天里，也不要发给任何人。

## 这个工程里有什么

- App 名：Mof Music
- 图标：黑胶唱片图（液态玻璃那套），全套尺寸都生成好了。
- bundle id：`com.mofmusic.app`。自签时可以改。AltStore / SideStore 签的时候可能会自动给它加后缀改掉，这是正常的，不用管。
- 最低 iOS 版本：16.0。选 16 是因为再低的版本网页音频和锁屏控件支持更差；16 能覆盖绝大多数还在用的 iPhone，又不像 17 那样把老机器挡在外面。
- 横竖屏都支持。真站横屏的样子（空间、蒙太奇那些）照常能用。
- 全屏显示。安全区和灵动岛的避让交给网页自己处理（真站早就适配好了），外壳不加额外边距，底栏不会被顶起来。

## 后台播放和锁屏控件（如实说）

已经做好的：

- Info.plist 里开了后台音频（UIBackgroundModes = audio）。
- 代码里把音频类别设成 playback（真正播放时系统激活，不会一打开 App 就打断别的音乐）。
- 网页音频不用再点一下才能出声（自动播放已放开）。

所以切后台、锁屏后，歌应该能继续放。

锁屏和灵动岛上的播放控件，靠的是网页里的 MediaSession。WKWebView（App 里用的网页组件）对 MediaSession 的支持，不保证和 Safari 桌面版完全一样：歌名、封面、上一首下一首这些，大概率能显示，但不敢打包票说和 Safari 里一模一样。这个只能装到真机上看，哪里不对再针对性改。

## 数据会不会丢

不会因为关 App 就丢。网页存储用的是持久化的（WKWebsiteDataStore.default()），localStorage、IndexedDB、缓存都落盘保存。

UID 绑定、Mof 歌单、封面缓存都在里面，关掉 App 再打开还在。

注意：删掉 App 重装，里面的数据会跟着删。重装后重新同步一次 UID 就能恢复歌单。

## 文件结构

```
mof-music-ios/
├── README.md                  本说明
├── build-ipa.sh               Mac 上一键编未签名 IPA
├── project.yml                XcodeGen 工程描述（可选，工程已生成好）
├── .github/workflows/
│   └── build-ipa.yml          GitHub Actions 自动编译
├── MofMusic.xcodeproj/        Xcode 工程（scheme 已共享）
└── MofMusic/
    ├── MofMusicApp.swift      入口，设置后台音频
    ├── ContentView.swift      全屏布局
    ├── WebView.swift          WKWebView，持久存储、自动播放
    ├── Info.plist             后台音频、横竖屏、App 名
    └── Assets.xcassets/       图标全套尺寸
```

## 图标说明

图标源图是 512×512 的黑胶图。App 需要的最大尺寸是 1024×1024，那张是放大生成的，近看可能有点糊。桌面上显示的尺寸（180×180 等）都是从原图缩小或等比生成的，清楚的。以后有 1024 的原图，换掉 `Assets.xcassets/AppIcon.appiconset/` 里那张最大的就行。
