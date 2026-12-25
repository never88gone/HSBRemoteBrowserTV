# HSBRemoteFlutter（糖葫芦遥控器 · 跨平台版）

基于 **FVM Flutter 3.44.9 (Dart 3.12.2)** 将 `HSBWatchApp/HSBWatchCompanion`（iOS 原生）迁移至 **Android + iOS** 双平台架构。原 `HSBWatchApp/` 保留作为协议对照与 Apple Watch (`watchOS`) 独立端工程。

## 环境与运行

```bash
# 使用项目锁定的 FVM Flutter 3.44.9
fvm flutter pub get
fvm flutter analyze
fvm flutter test

# 构建 / 运行 Android
fvm flutter build apk --debug
fvm flutter run -d <android-device-id>

# 构建 / 运行 iOS
fvm flutter build ios --no-codesign
fvm flutter run -d <ios-device-id>
```

## 目录架构

- `lib/app/`：`HSBRemoteApp` 根容器、Provider DI、前后台生命周期与路由表（`AppRoutes`）
- `lib/domain/models/`：设备、连接状态、协议常量、DesktopHost、IPTV、LLM 领域模型
- `lib/data/services/`：流式 JSON 粘包拆包解析器、Equal Jitter 重连策略、Wake-on-LAN、持久化存储与原生桥接封装（`PlatformBridge`）
- `lib/data/protocols/`：
  - `screen/`：糖葫芦大屏浏览器 (`_thltv._tcp:56789`) TLS 1.2 PSK + JSON 协议
  - `desktop/`：跨平台桌面宿主 (`_hsbdesktop._tcp`) WSS + `HSBF` 20 字节二进制监控流协议
  - `android_tv/`：Android TV Remote v2 (Polo 配对 + Protobuf 控制报文)
  - `apple_tv/`：TLV8 / OPACK / CompanionFrame 编解码、TCP 探测与 WoL/多端口敲门唤醒
  - `mac_airplay/`：macOS 隔空播放接收器（端口 7000）探测与媒体指令分发
  - `coordinator/`：`HSBConnectionStateMachine` 与 `DualModeRemoteCoordinator`（含触控/按键/系统/大屏路由）
- `lib/data/repositories/`：`IPTVRepository`、`LLMRepository`
- `lib/ui/core/`：`DuoPalette`、`DuoMetrics`、`buildDuoDarkTheme`、`DuoCard`、`hsbL`
- `lib/ui/features/`：`launch`、`home`、`scanner`、`remote`、`iptv`、`pdf`、`desktop`、`llm`、`settings`

## 原生桥接（`com.nevergone.hsbremote/native`）

- **Android (`android/app/src/main/kotlin/.../MainActivity.kt`)**：
  - `NsdManager` + `WifiManager.MulticastLock` 局域网 mDNS 服务发现
  - BouncyCastle `bctls-jdk18on:1.78.1` + `bcprov-jdk18on:1.78.1` 实现 **TLS 1.2 PSK** 客户端（与 TV 端 `PSKTlsServer` 对齐）
  - 触觉震动、相册快照保存、`hsbremote://` Deep Link
- **iOS (`ios/Runner/AppDelegate.swift`)**：
  - `Network.framework` `NWBrowser` (含 `includePeerToPeer`) 局域网 Bonjour 服务发现
  - `Network.framework` `NWConnection` + `sec_protocol_options_add_pre_shared_key` 实现 **TLS 1.2 PSK** 客户端
  - `WatchConnectivity` 状态与事件转发、`AVAudioSession` AirPlay 路由检测、`PHPhotoLibrary` 相册保存、`UIImpactFeedbackGenerator` 震动
