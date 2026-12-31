# 🍬 糖葫芦遥控器 (Tanghulu Smart Remote)

![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20macOS%20Desktop%20Host-007AFF.svg?style=for-the-badge&logo=flutter)
![Flutter](https://img.shields.io/badge/Flutter-3.44.9-02569B.svg?style=for-the-badge&logo=flutter)
![Dart](https://img.shields.io/badge/Dart-3.12.2-0175C2.svg?style=for-the-badge&logo=dart)
![License](https://img.shields.io/badge/License-Proprietary-FF9500.svg?style=for-the-badge)

> **跨平台 Flutter 无线遥控器与大屏/桌面协同中枢。**  
> 本仓库已全面迁移至 **Flutter（Android + iOS 双端）**，移除旧版 Swift 原生工程 `HSBWatchApp/`，统一维护包名 `com.never88gone.thlbrowserios`，并内置官方标准 ARB **中英文双语**（`app_zh.arb` / `app_en.arb` + iOS `InfoPlist.strings` + Android `strings.xml`）。

---

## 📁 仓库结构 (Repository Layout)

```text
HSBRemoteBrowserTV/
├── HSBRemoteFlutter/          # Android + iOS 跨平台 Flutter 遥控器主工程
│   ├── lib/
│   │   ├── app/               # 路由、应用入口、AppLocaleController
│   │   ├── l10n/              # 官方标准 ARB 多语言（app_zh.arb / app_en.arb）
│   │   ├── domain/            # 模型与协议动作常量
│   │   ├── data/              # TLS-PSK / Android TV / Apple TV / 桌面宿主 / IPTV / LLM
│   │   └── ui/                # 首页、双模遥控、触控板、IPTV、PDF、设置与子页
│   ├── android/               # Android 原生宿主（含 values / values-zh / values-en）
│   ├── ios/                   # iOS 原生宿主（含 en.lproj / zh-Hans.lproj InfoPlist.strings）
│   ├── test/                  # 协议单测与双语/UI 组件测试
│   ├── integration_test/      # tvOS / macOS 实机联动 E2E 脚本
│   └── docs/CI_RELEASE.md     # GitHub Actions 双端打包与分发说明
├── HSBDesktopHost/            # 配套桌面端宿主工程（macOS / Windows）
└── .github/workflows/
    └── flutter_release.yml    # dev -> 内部分发 / main -> 公开分发
```

---

## 🌐 多语言支持 (Localization)

- **Flutter UI 层**：使用 `flutter_localizations` + `intl` + ARB 文件（`HSBRemoteFlutter/lib/l10n/app_zh.arb`、`app_en.arb`），在「设置 → 应用语言 / App Language」中支持 **跟随系统 / 简体中文 / English** 实时切换。
- **iOS 原生层**：已配置 `CFBundleLocalizations` (`en`, `zh-Hans`) 及 `en.lproj/InfoPlist.strings`、`zh-Hans.lproj/InfoPlist.strings`（本地化应用名与全部系统权限描述）。
- **Android 原生层**：已配置 `values/strings.xml`（默认英文）、`values-en/strings.xml`、`values-zh/strings.xml`、`values-zh-rCN/strings.xml`（本地化应用名）。

---

## ⚡ 快速开始 (Getting Started)

使用 FVM Flutter `3.44.9`：

```bash
cd HSBRemoteFlutter
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
```

运行到模拟器或真机：

```bash
flutter run -d <DEVICE_ID>
```

---

## 🚀 双端打包与分发 (CI/CD)

详见 [HSBRemoteFlutter/docs/CI_RELEASE.md](HSBRemoteFlutter/docs/CI_RELEASE.md)：

- **`dev` 分支**：内部分发（Google Play `internal` + TestFlight 内部测试）
- **`main` 分支**：公开分发（Google Play `production` + TestFlight 外部公开测试）
- **统一编译号**：`YYDDDHHMM`（`TZ=Asia/Shanghai date +"%y%j%H%M"`，例如 `260012014`）
- **统一包名 / Bundle ID**：`com.never88gone.thlbrowserios`

---

## 📜 许可协议 (License)

Copyright © 2026 Tanghulu Team. All rights reserved.
