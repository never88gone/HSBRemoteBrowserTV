# Flutter 双端 CI/CD 发布指南（Google Play & TestFlight）

对应工作流：[flutter_release.yml](file:///Volumes/MacintoshData/Work/MY/Project/Product/HSBRemoteBrowserTV/.github/workflows/flutter_release.yml)

## 分支与分发轨道映射

| 分支 | 分发类型 | Android (Google Play) | iOS (TestFlight) |
| :--- | :--- | :--- | :--- |
| `dev` | **内部分发** | `internal` 内部测试轨道 | 仅上传至 TestFlight 内部测试（`distribute_external: false`） |
| `main` | **公开分发** | `production` 正式公开轨道 | 上传至 TestFlight 并提交外部公开测试组审核（`distribute_external: true`） |

> 注：旧版 Swift 原生工程（`HSBWatchApp/`）与旧工作流（`deploy.yml` / `ci_build_check.yml` / `.gitlab-ci.yml`）已移除，仓库现仅保留 Flutter 双端发布流水线。可在 GitHub Actions 中通过 `workflow_dispatch` 手动触发。

## 版本号与递增策略

- **营销版本号 (`build_name`)**：读取 `HSBRemoteFlutter/pubspec.yaml` 中 `version:` 的主版本号（当前 `1.0.6`）。
- **双端统一编译号（Android `versionCode` / iOS `buildNumber`）**：使用 `YYDDDHHMM`（`TZ=Asia/Shanghai date +"%y%j%H%M"`，即 2 位年 + 当年第几天 `001`–`366` + 时分；例如 2026 年第 1 天 20:14 为 `260012014`，最大值 `993662359` 小于 Google Play `int32` 上限 `2147483647`）。

## 需要配置的 GitHub Secrets

前往仓库 `Settings -> Secrets and variables -> Actions` 配置以下密钥：

### 1. Android（已从 `publicinfo/google` 同步至 GitHub Secrets）

| Secret 名称 | 说明 | 状态 |
| :--- | :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | `thl.jks` 的 Base64 字符串 | ✅ 已同步 |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore 密码 | ✅ 已同步 |
| `ANDROID_KEY_ALIAS` | Key 别名（`thl`） | ✅ 已同步 |
| `ANDROID_KEY_PASSWORD` | Key 密码 | ✅ 已同步 |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | `google-play-api.json` 服务账号密钥（`google-play-api@never88gone.iam.gserviceaccount.com`） | ✅ 已同步 |

> 本地 Gradle（`android/app/build.gradle.kts`）已自动按顺序探测：`android/key.properties` → 环境变量 `ANDROID_KEYSTORE_*` → `/Volumes/MacintoshData/Work/MY/Project/publicinfo/google/key.properties` → 回退 `debug`。

> 首次发布需在 Google Play Console 手动创建包名 `com.never88gone.thlbrowserios` 的应用并上传第一份 `.aab`，之后即可由 GitHub Actions 全自动推送 `internal` / `production` 轨道。

### 2. iOS（TestFlight 发布）

可直接复用的现有密钥（iOS Bundle ID 已统一为 `com.never88gone.thlbrowserios`）：
- `BUILD_PROVISION_PROFILE_BASE64`（`com.never88gone.thlbrowserios` 对应的 App Store Distribution `.mobileprovision`）
- `BUILD_CERTIFICATE_BASE64`（Apple Distribution `.p12` 证书 Base64）
- `P12_PASSWORD`（`.p12` 密码）
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `APP_STORE_CONNECT_KEY_CONTENT`（`.p8` 原文或 Base64）

可选新增密钥：
- `FLUTTER_IOS_PROVISION_PROFILE_BASE64`：如需为 Flutter 单独覆盖描述文件时使用，默认留空自动使用 `BUILD_PROVISION_PROFILE_BASE64`。
- `APP_STORE_CONNECT_BETA_GROUP`：`main` 分支提交 TestFlight 外部公开测试的目标组名称（如 `Public Beta`）。
