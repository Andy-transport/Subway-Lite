# Xcode Cloud 试运行说明（轻地铁）

状态：本地已准备，**未推送、未在 Xcode Cloud 编译**。第一次云端运行仍可能暴露
Xcode Cloud 环境差异，下面列了需要后台操作和首跑要核对的点。

## 原理

现有流水线是裸 `swiftc` + 手工组装 `.app`（含 Live Activity、WidgetIntents
两个 appex 和 Watch 版），`build.sh` 是唯一真实构建入口。这次不改这条流水线
的产物逻辑，只给它套一个 Xcode Cloud 能识别的最小工程：

- `SubwayLiteCloud.xcodeproj`：一个占位 iOS App target
  （Bundle ID `com.SubwayLite.Au`，产品名 `Subway Tools.app`，iOS 16+，
  iPhone/iPad），共享 scheme `SubwayLiteCloud`。
- `XcodeCloudStub/main.swift`：占位 App，只为让 Xcode 有可归档的 target。
- `XcodeCloudStub/build-real-app.sh`：target 的 Run Script build phase。
  把 `app/`、`web/`、`build.sh` 复制到 DerivedData 工作区，运行现有
  `build.sh`，校验真 App（Bundle ID、App Intents metadata、两个 appex、
  Watch 版），然后用真 App 替换占位产物，Xcode 随后归档真 App。
  任一校验失败都会让构建失败，占位 App 不会静默进归档。
- `ci_scripts/`（与 `.xcodeproj` 同级，三个脚本均须可执行）：
  - `ci_post_clone.sh`：核对 checkout 文件齐全、打印 Xcode 版本。
  - `ci_pre_xcodebuild.sh`：归档动作必须是 `SubwayLiteCloud` scheme，
    Xcode 必须是 release 27.2/27.3，否则提前失败省额度。
  - `ci_post_xcodebuild.sh`：校验归档里的真 App（版本、Watch 版本一致、
    metadata、appex），把 `Payload/Subway Tools.app` 打成
    `Subway-Lite-<版本>-<train>.ipa` 存进 `.xcarchive` 根目录，并打印
    大小和 SHA-256。
- `build.sh` 只加了 Xcode Cloud 分支：云端不能 `sudo xcode-select`，
  改为尊重 workflow 选定的工具链（`DEVELOPER_DIR`），但仍拒绝
  27.2/27.3 以外的 Xcode。GitHub/Codemagic 路径不变。

为什么真 App 必须在 build phase 注入、不能只靠 `ci_post_xcodebuild.sh`
生成 IPA：Xcode Cloud 自定义脚本创建的文件会被删除、不进可下载产物；
可下载的只有归档、日志和测试结果。所以 IPA 打进 `.xcarchive` 里随归档
一起下载。若首跑发现归档内 IPA 没被保留，可从归档的
`Products/Applications/Subway Tools.app` 自行打包（见下），或配置可选
上传环境变量。

签名：工程 `CODE_SIGNING_ALLOWED=NO`，产物与现有流水线一致（ad-hoc
嵌套签名、未正式签名，之后走现有签名/TestFlight 上传流程）。两个 appex
和 Watch 版不是 Xcode target，Xcode Cloud 的分发签名没有建模，
**不要**选 TestFlight/App Store 分发准备，也不要加 TestFlight
post-action，否则可能签名失败或把未建模的嵌套包送去分发。

## 后台操作（App Store Connect / Xcode，一次性）

前提：这些文件先推送到 GitHub 仓库 `Andy-transport/Subway-Tools` 的
`native-26h` 分支（推送时确认 `ci_scripts/*.sh` 和
`XcodeCloudStub/build-real-app.sh` 在 Git 里是可执行模式 `100755`，
例如 `git ls-files -s ci_scripts XcodeCloudStub`；不可执行的
ci 脚本会被 Xcode Cloud 静默跳过）。

1. 用家长的开发者账号登录 App Store Connect，打开轻地铁 App →
   **Xcode Cloud** → 创建 workflow（或在 Xcode 里打开
   `SubwayLiteCloud.xcodeproj`，Report navigator → Cloud → Get Started；
   首次配置需要 Account Holder / Admin / App Manager 权限）。
2. 产品选 Bundle ID `com.SubwayLite.Au` 的 App；源码仓库连接
   GitHub `Andy-transport/Subway-Tools`（按提示授权 Xcode Cloud 的
   GitHub App 访问该仓库），项目文件选根目录的
   `SubwayLiteCloud.xcodeproj`。
3. Workflow 设置：
   - **Start Condition**：手动（Manual / 不自动触发），避免每次推送
     都消耗每月 25 小时免费额度；需要时手动 Start Build 选
     `native-26h` 分支。
   - **Environment**：Xcode 选 release 版 27.3（没有就 27.2，不要
     beta）；macOS 选最新 release；勾选 Clean。
   - **Actions**：只加一个 **Archive**（平台 iOS，scheme
     `SubwayLiteCloud`）。不要再加 Build/Test/Analyze——每个 action
     都会重跑一遍 `build.sh`，白烧额度。
   - Archive 的 **Deployment Preparation** 选 **None**。
   - **Post-Actions**：不加 TestFlight 分发；通知按需。
4. 保存后手动 Start Build，分支选 `native-26h`。
5. 构建完成后在 App Store Connect 的 Xcode Cloud build 页面
   **Artifacts** 下载归档（`.xcarchive`，产物保留约 30 天）。
   IPA 在归档根目录：`Subway-Lite-1.0.0-26B15.ipa`（版本号随
   `app/Info.plist`）。核对日志里 `ci_post_xcodebuild.sh` 打印的
   SHA-256 后，再走现有签名/投 TestFlight 流程。

若归档里没有 IPA（首跑需验证），手动从归档打包：

```sh
mkdir -p /tmp/metro-ipa/Payload
ditto "<归档>.xcarchive/Products/Applications/Subway Tools.app" \
      "/tmp/metro-ipa/Payload/Subway Tools.app"
cd /tmp/metro-ipa && zip -r -y Subway-Lite.ipa Payload
```

可选：workflow Environment 里加 secret 环境变量
`METRO_IPA_UPLOAD_URL`（HTTP PUT 地址），`ci_post_xcodebuild.sh`
会把 IPA 上传过去；`METRO_IPA_UPLOAD_TOKEN` 可选，作为 Bearer
token 发送。两者都不会打印到日志。默认不配置则不上传。

## 首跑风险（未验证，不要当已跑通）

- Xcode Cloud 构建环境能否访问 `build.sh` 下载的 CDN
  （腾讯 COS 的配线图 SVG/PDF、unpkg 的 JS 库；`web/vendor/` 被
  gitignore，云端每次都要下载）。
- `CODE_SIGNING_ALLOWED=NO` 的归档在 Deployment Preparation=None
  下是否被 Xcode Cloud 接受。
- Run Script phase 替换产物后，Xcode 后续的 Info.plist 处理 /
  Swift 库嵌入是否会覆盖真 App 内容（已关
  `ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES` 并在 post 脚本校验
  metadata/appex/Watch，覆盖会在校验处失败而不是静默出坏包）。
- `.xcarchive` 内 IPA 是否随产物保留（不保留就用上面的手动打包
  或可选上传）。
- Xcode Cloud 自己的 build number 计数可能写进归档元数据；
  真 App 的 `CFBundleVersion` 由 `build.sh` 决定，post 脚本会
  校验主 App 与 Watch 版本一致。
- 构建时长与额度：`build.sh` 全量编译 + 下载，单次归档可能
  十几分钟量级，25 小时/月免费额度要注意手动触发。

## 回滚

删掉 `SubwayLiteCloud.xcodeproj/`、`XcodeCloudStub/`、`ci_scripts/`、
本文件即可；`build.sh` 的 Xcode Cloud 分支只在
`CI_XCODE_CLOUD=TRUE` 时生效，不影响 GitHub/Codemagic。
