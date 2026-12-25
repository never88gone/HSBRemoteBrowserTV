// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Tanghulu Remote';

  @override
  String get launchTagline => 'Smart Cross-Platform TV & Desktop Hub';

  @override
  String get commonBack => 'Back';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonConnect => 'Connect';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonOk => 'OK';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSwitch => 'Switch';

  @override
  String get commonGotIt => 'Got It';

  @override
  String get commonNotNow => 'Not Now';

  @override
  String get commonOffline => 'Offline';

  @override
  String get commonReady => 'Ready';

  @override
  String get commonLinking => 'Linking...';

  @override
  String get commonClose => 'Close';

  @override
  String get commonGenerate => 'Generating...';

  @override
  String get homeQuickControlCenter => 'QUICK CONTROL CENTER';

  @override
  String get homeOpenDualRemote => 'Open Dual-Mode Remote';

  @override
  String get homeScanQr => 'Scan QR';

  @override
  String get homeAiChat => 'AI Chat';

  @override
  String get homeAiModels => 'AI Models';

  @override
  String get homeSettings => 'Settings';

  @override
  String get homeDevicesTitle => 'TV & Desktop';

  @override
  String homeDevicesAvailable(int count) {
    return '$count found';
  }

  @override
  String get homeScanningHint =>
      'Scanning for Apple TV, Windows / Mac hosts & TV browsers...';

  @override
  String get homeScanningSubHint =>
      'Ensure all devices are on the same Wi-Fi, or tap \"Open Dual-Mode Remote\" / \"Scan QR\".';

  @override
  String get homeConnectByIp => 'Connect by IP';

  @override
  String get homeWearableHardware => 'Wearable & Hardware';

  @override
  String homeWearableSummary(int count, int target) {
    return 'Watch Hub · Actions $count/$target · Apps & Radar';
  }

  @override
  String get homeDeviceType => 'Device Type';

  @override
  String get homeDesktopHostPort => 'Desktop Host (56890)';

  @override
  String get homeMacAirPlayPort => 'Mac AirPlay (7000)';

  @override
  String get homeIpAddress => 'IP Address';

  @override
  String get homeIpHint => 'e.g. 192.168.1.50';

  @override
  String get homePort => 'Port';

  @override
  String get remoteTabMain => 'Remote';

  @override
  String get remoteTabApps => 'Apps';

  @override
  String get remoteTabSystem => 'System';

  @override
  String get remoteTabTouch => 'Touch';

  @override
  String get remoteTabIptv => 'IPTV';

  @override
  String get remoteTabPdf => 'PDF';

  @override
  String remoteStatusTv(String status) {
    return 'TV: $status';
  }

  @override
  String remoteStatusSys(String status) {
    return 'Sys: $status';
  }

  @override
  String get remotePairPrompt => 'TV not linked? Tap to scan pairing QR';

  @override
  String get remotePairReconnecting => 'Connecting to TV... Tap to rescan QR';

  @override
  String get remotePairCodeHint => 'Enter pairing code shown on screen';

  @override
  String get remotePairSubmit => 'Pair';

  @override
  String get remoteSeekBack10 => '-10s';

  @override
  String get remoteSeekForward10 => '+10s';

  @override
  String get remotePlayPauseLines => 'Play /\nPause';

  @override
  String get remoteHome => 'Home';

  @override
  String get remoteMute => 'Mute';

  @override
  String get remoteSleep => 'Sleep';

  @override
  String get remoteWake => 'Wake';

  @override
  String get remoteVolDown => 'Vol -';

  @override
  String get remoteVolUp => 'Vol +';

  @override
  String get remoteManageReconnect => 'Reconnect';

  @override
  String get remoteManageRescan => 'Rescan Pairing QR';

  @override
  String get remoteManageDisconnect => 'Disconnect & Forget';

  @override
  String get keyboardTitle => 'Send text to Mac / TV';

  @override
  String get keyboardDel => 'Del';

  @override
  String get keyboardSpace => 'Space';

  @override
  String get keyboardEnter => 'Enter';

  @override
  String get keyboardHint => 'Type to send to active focus...';

  @override
  String get touchpadSystemHint => 'System Touch · Swipe focus · Tap to select';

  @override
  String get touchpadCursorHint =>
      '1-finger move cursor · 2-finger smooth scroll';

  @override
  String get touchpadModeSystem => 'System';

  @override
  String get touchpadModeCursor => 'Cursor';

  @override
  String get touchpadNavBack => 'Back';

  @override
  String get touchpadNavForward => 'Forward';

  @override
  String get touchpadNavReload => 'Reload';

  @override
  String get touchpadNavHome => 'Home';

  @override
  String get touchpadNavZoom => 'Zoom';

  @override
  String get touchpadLeftClick => 'Left Click';

  @override
  String get touchpadRightBack => 'Right / Back';

  @override
  String get appsEcosystemHeader => 'Tanghulu Ecosystem';

  @override
  String get appsEcosystemTag => 'One link · Instant';

  @override
  String get appsSystemHeader => 'System & TV Apps';

  @override
  String get appBrowserName => 'Tanghulu Browser';

  @override
  String get appBrowserSub => '4K WebKit · 5.5x Precision Cursor';

  @override
  String get appTvName => 'Tanghulu TV';

  @override
  String get appTvSub => 'Live TV · EPG Guide · Instant Switch';

  @override
  String get appPdfName => 'Tanghulu PDF';

  @override
  String get appPdfSub => 'Presentations · Wireless Laser Pen';

  @override
  String get appAppleTvSub => 'Streaming movies & shows';

  @override
  String get appStoreSub => 'TV app marketplace';

  @override
  String get appSettingsName => 'Settings';

  @override
  String get appSettingsSub => 'Core TV preferences';

  @override
  String get appMusicSub => 'Lossless living room audio';

  @override
  String get appYoutubeSub => 'Global videos & clips';

  @override
  String get appPhotosName => 'Photos';

  @override
  String get appPhotosSub => '4K slideshows & albums';

  @override
  String get guideBrowserTitle => 'Tanghulu TV Browser Control';

  @override
  String get guideBrowserSub =>
      'Scan the TV QR code for precision cursor & live translation';

  @override
  String get guideBrowserStep1Title => 'Open Tanghulu Browser on TV';

  @override
  String get guideBrowserStep1Detail =>
      'Launch the app on Apple TV or Android TV using your remote.';

  @override
  String get guideBrowserStep2Title => 'Show the pairing QR code';

  @override
  String get guideBrowserStep2Detail =>
      'Open the Tanghulu Remote QR code from the sidebar or settings.';

  @override
  String get guideBrowserStep3Title => 'Scan to pair instantly';

  @override
  String get guideBrowserStep3Detail =>
      'Tap below to scan and establish an encrypted TLS 1.2 PSK link.';

  @override
  String get guideBrowserPrimary => 'Scan TV QR Code';

  @override
  String get guideSystemTitle => 'Native TV Remote Pairing';

  @override
  String get guideSystemSub =>
      'Control TV home screen, volume, system keys and apps';

  @override
  String get guideSystemStep1Title => 'Same local Wi-Fi network';

  @override
  String get guideSystemStep1Detail =>
      'Ensure your phone and Apple TV / Android TV share the same Wi-Fi.';

  @override
  String get guideSystemStep2Title => 'Check the code on TV screen';

  @override
  String get guideSystemStep2Detail =>
      'Apple TV shows a 4-digit PIN; Android TV shows a 6-char hex code.';

  @override
  String get guideSystemStep3Title => 'Enter code to pair permanently';

  @override
  String get guideSystemStep3Detail =>
      'Enter the code on your phone once for automatic reconnection.';

  @override
  String get guideSystemPrimary => 'Connect & Enter Code';

  @override
  String get iptvImportTitle => 'Import M3U / IPTV Source';

  @override
  String get iptvSourceName => 'Source Name';

  @override
  String get iptvM3uUrl => 'M3U URL';

  @override
  String get iptvEpgUrl => 'EPG URL (optional)';

  @override
  String get iptvImportBtn => 'Import';

  @override
  String get iptvManageSources => 'Manage Sources & EPG';

  @override
  String get iptvAddSource => '+ Import';

  @override
  String get iptvNoSources =>
      'No synced sources yet. Tap \"+ Import\" to add an M3U playlist.';

  @override
  String iptvChannelCount(int count) {
    return '$count channels';
  }

  @override
  String get iptvSelectChannel => 'Select a channel below';

  @override
  String get iptvConnectToBrowse => 'Connect TV to select';

  @override
  String get iptvTvOffline => 'TV Not Connected';

  @override
  String get iptvTowerChannel => 'CHANNEL CH';

  @override
  String get iptvTowerVolume => 'VOLUME VOL';

  @override
  String get iptvMute => 'Mute';

  @override
  String get iptvPlay => 'Play';

  @override
  String get iptvPause => 'Pause';

  @override
  String get iptvEpg => 'EPG';

  @override
  String get iptvList => 'List';

  @override
  String get iptvRefresh => 'Refresh';

  @override
  String get iptvFavorites => 'Favorites';

  @override
  String get iptvFavoritesEmpty =>
      'Favorite channels on TV or below for instant one-tap access.';

  @override
  String get iptvDirectoryTitle => 'Channel Directory';

  @override
  String get iptvGroupAll => 'All';

  @override
  String get iptvSearchHint => 'Search channels';

  @override
  String get iptvNoMatching =>
      'No matching channels. Check TV playlist or search filter.';

  @override
  String get iptvConnectToLoad => 'Connect TV to load channels.';

  @override
  String get iptvLoadTimeout =>
      'Channel list timed out. Make sure Tanghulu TV is open.';

  @override
  String get iptvRetry => 'Retry';

  @override
  String get iptvNumberPad => 'Number Pad';

  @override
  String get iptvEnterChannelNum => 'Enter channel #';

  @override
  String iptvAutoSwitchHint(String digits) {
    return '$digits · auto switch in 2s';
  }

  @override
  String get iptvWaitingPlay => 'Connected · Ready';

  @override
  String get iptvPlayingNow => 'Playing';

  @override
  String iptvChannelUnit(String digits) {
    return 'CH $digits';
  }

  @override
  String get pdfPrevPage => 'Prev Page';

  @override
  String get pdfNextPage => 'Next Page';

  @override
  String get pdfJumpFirst => 'First';

  @override
  String get pdfUndo => 'Undo';

  @override
  String get pdfClear => 'Clear';

  @override
  String get pdfJumpLast => 'Last';

  @override
  String get pdfLaserTitle => 'Laser & Canvas';

  @override
  String get pdfWideLaserTitle => '16:9 Live Laser & Canvas';

  @override
  String get pdfLinked => 'Linked';

  @override
  String get pdfOffline => 'Offline';

  @override
  String get pdfLaserActive => 'Laser Spot';

  @override
  String get pdfPermanentInk => 'Permanent Ink';

  @override
  String pdfStrokeStats(int count, int width) {
    return '$count strokes · ${width}pt';
  }

  @override
  String get pdfBrushSettings => 'Color & Stroke';

  @override
  String get pdfLaserModeLabel => 'Laser Spotlight Mode';

  @override
  String get pdfInkModeLabel => 'Persistent Annotation Mode';

  @override
  String get pdfTimerLabel => 'Speaker Timer';

  @override
  String get pdfCanvasHint => 'Swipe here to draw or highlight on TV';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAi => 'AI & Automation';

  @override
  String get settingsModelCenter => 'AI Model Center';

  @override
  String get settingsModelCenterSub => 'Custom API & on-device catalog';

  @override
  String get settingsAiLab => 'On-Device AI Lab';

  @override
  String get settingsAiLabSub => 'Live translate · TV control · Assistant';

  @override
  String get settingsSectionLang => 'Language & Preferences';

  @override
  String get settingsAppLanguage => 'App Language';

  @override
  String get settingsFollowSystem => 'Follow System';

  @override
  String get settingsSrcLang => 'Source Language';

  @override
  String get settingsDstLang => 'Target Language';

  @override
  String get settingsAutoDetect => 'Auto Detect';

  @override
  String get settingsPickSrcTitle => 'Select Source Language';

  @override
  String get settingsPickDstTitle => 'Select Target Language';

  @override
  String get settingsSectionAbout => 'About & Support';

  @override
  String get settingsOpenSource => 'Open Source Libraries';

  @override
  String get settingsPrivacy => 'Privacy Policy';

  @override
  String get settingsPrivacyBody =>
      'Tanghulu Remote uses 100% local peer-to-peer encrypted communication.\nAll commands and pairing keys stay securely on your device and are never uploaded to third-party servers.';

  @override
  String get settingsContact => 'Contact Us';

  @override
  String get settingsContactBody =>
      'Tanghulu Team\nFor feedback or technical support, please reach out via App Store reviews or project issues.';

  @override
  String get settingsAbout => 'About Us';

  @override
  String get settingsAboutTitle => 'About Tanghulu Remote';

  @override
  String get settingsAboutBody =>
      'Tanghulu Remote (Flutter Cross-Platform)\nVersion 1.0.6 (Build 1)\nSupports Android & iOS with Tanghulu TV Browser, Android TV, Apple TV, macOS AirPlay and Desktop Host.';

  @override
  String get settingsFooterVersion => 'Tanghulu Remote Flutter v1.0.6 (1)';

  @override
  String get aiModelsTitle => 'AI Models';

  @override
  String get aiModelsApiConfig => 'API Config';

  @override
  String get aiModelsAddModel => 'Add Model';

  @override
  String get aiModelsSectionEngine => 'Engine & Translation';

  @override
  String get aiModelsActiveEngine => 'Active AI Engine';

  @override
  String get aiModelsEngineBuiltIn => 'Built-in AI Engine (Ready)';

  @override
  String aiModelsEngineCustom(String model) {
    return 'Custom API · $model';
  }

  @override
  String get aiModelsCustomApi => 'Custom LLM API Mode';

  @override
  String get aiModelsCustomApiSub =>
      'Connect directly to Ollama / LMStudio / DeepSeek or OpenAI APIs.';

  @override
  String get aiModelsNativeTrans => 'System Translation Engine';

  @override
  String get aiModelsNativeTransSub =>
      'Prefer native translation; reserve local LLM for JS scripting.';

  @override
  String get aiModelsSectionCatalog => 'On-Device Model Catalog';

  @override
  String get aiModelsDownload => 'Download';

  @override
  String aiModelsDownloadHint(String name, String size) {
    return 'Model $name ($size) download is hosted on the desktop companion.';
  }

  @override
  String get aiModelsAddHint =>
      'Recommended: configure LAN Ollama or cloud APIs via \"API Config\".';

  @override
  String get aiModelsConfigTitle => 'Custom LLM API Settings';

  @override
  String get aiModelsConfigSub =>
      'Supports Ollama / LMStudio / DeepSeek / OpenAI-compatible endpoints';

  @override
  String get aiModelsPresetLabel => 'Provider Preset';

  @override
  String get aiModelsEndpointLabel => 'API Endpoint';

  @override
  String get aiModelsModelLabel => 'Model Name';

  @override
  String get aiModelsKeyLabel => 'API Key (encrypted)';

  @override
  String get aiModelsSaveBtn => 'Save Configuration';

  @override
  String get aiModelsSavedToast => 'LLM API configuration saved securely';

  @override
  String aiModelsSyncedFrom(String name) {
    return 'Synced from desktop host \"$name\"';
  }

  @override
  String get aiLabTitle => 'On-Device AI Lab';

  @override
  String get aiAssistantTitle => 'AI Assistant';

  @override
  String get aiLabEngineReadyBuiltIn =>
      'Built-in AI Engine Ready (Instant Response)';

  @override
  String aiLabEngineReadyCustom(String model) {
    return 'Custom LLM API Ready ($model)';
  }

  @override
  String get aiLabTabTranslate => 'Translate';

  @override
  String get aiLabTabControl => 'TV Control';

  @override
  String get aiLabTabAssistant => 'Assistant';

  @override
  String aiLabFrom(String lang) {
    return 'From: $lang';
  }

  @override
  String aiLabTo(String lang) {
    return 'To: $lang';
  }

  @override
  String get aiLabPromptTrans1 => 'Translate: \'Hello world\'';

  @override
  String get aiLabPromptTrans2 => 'Translate: \'Enjoy the movie\'';

  @override
  String get aiLabPromptTrans3 => 'Translate: \'See you soon\'';

  @override
  String get aiLabPromptCtrl1 => 'Open TV browser';

  @override
  String get aiLabPromptCtrl2 => 'Volume up twice';

  @override
  String get aiLabPromptCtrl3 => 'Mute and pause';

  @override
  String get aiLabPromptAsst1 => 'Recommend a sci-fi film';

  @override
  String get aiLabPromptAsst2 => 'How to pair TV?';

  @override
  String get aiLabPromptAsst3 => 'List TV features';

  @override
  String get aiLabInputHint => 'Enter text to translate with on-device AI...';

  @override
  String get aiLabStartBtn => 'Start AI Generation';

  @override
  String get aiLabDisclaimer =>
      'Note: AI output is generated locally for reference only.';

  @override
  String aiLabEmptyChatHint(String name) {
    return 'Tap a quick prompt or ask $name';
  }

  @override
  String get aiLabChatInputHint => 'Type a message...';

  @override
  String get watchPageTitle => 'Wearable & Hardware';

  @override
  String get watchHintIos => 'Keep this app open while using your Watch.';

  @override
  String get watchHintOther => 'Keep your phone and TV on the same Wi-Fi.';

  @override
  String get watchSyncEngineIos => 'WATCH SYNC ENGINE';

  @override
  String get watchSyncEngineOther => 'CROSS-PLATFORM ENGINE';

  @override
  String get watchTvLinkTitle => 'TV HARDWARE LINK';

  @override
  String watchTvLinkConnected(String name) {
    return 'Connected · $name';
  }

  @override
  String get watchTvLinkOffline => 'Offline · Tap for pairing guide';

  @override
  String get watchLatestAction => 'LATEST ACTION';

  @override
  String watchActionsProgress(int count, int target) {
    return 'Actions $count/$target';
  }

  @override
  String get watchWaitingSignal =>
      'Waiting for next gesture or button event...';

  @override
  String get watchGoalDialogTitle => 'Daily Interaction Goal';

  @override
  String get watchGoalDialogDesc =>
      'Track daily watch gestures and remote interactions.';

  @override
  String get watchGoalSave => 'Save Goal';

  @override
  String get watchGesturesTitleIos => 'Apple Watch Gestures';

  @override
  String get watchGesturesTitleOther => 'Low-Latency LAN Link';

  @override
  String get watchActive => 'Active';

  @override
  String get watchMetricLatency => 'Latency';

  @override
  String get watchMetricProtocol => 'Protocol';

  @override
  String get watchMetricSync => 'Sync';

  @override
  String get watchMetricFull => 'Full';

  @override
  String get watchGesturesDescIos =>
      'Use Digital Crown to switch channels, double-tap to confirm, or shake to refresh.';

  @override
  String get watchGesturesDescOther =>
      'Direct BouncyCastle TLS 1.2 PSK link with NsdManager auto discovery.';

  @override
  String get watchEcosystemTitle => 'Ecosystem Apps';

  @override
  String get watchQuickLaunch => 'Quick Launch';

  @override
  String get watchRadarTitle => 'mDNS Zero-Config Radar';

  @override
  String get watchRadarDesc =>
      'Supports Apple TV, Windows / Mac hosts & Tanghulu TV/Browser.';

  @override
  String get macAirPlayDirect => 'AirPlay Direct';

  @override
  String get macPlayingStatus => 'Playing · Native macOS AirPlay Audio';

  @override
  String get macIdleStatus => 'macOS Native AirPlay Media Control';

  @override
  String get macZeroInstallHint => 'Native macOS AirPlay · 100% Zero-Install';

  @override
  String get macHelpTitle => 'macOS Native AirPlay';

  @override
  String get macHelpBody =>
      'Enable the built-in receiver on your Mac:\n\nSystem Settings → General → AirDrop & Handoff → turn on AirPlay Receiver to control playback and volume.';

  @override
  String desktopHostLinked(String os) {
    return '$os Host Linked';
  }

  @override
  String get desktopTabTouch => 'Touch';

  @override
  String get desktopTabKeys => 'Keys';

  @override
  String get desktopTabPanel => 'Panel';

  @override
  String get desktopTabView => 'View';

  @override
  String get desktopTabChat => 'Chat';

  @override
  String get desktopTrackpadHint =>
      'Trackpad · 1-finger move/click · 2-finger scroll/right-click';

  @override
  String get desktopActionBack => 'Back';

  @override
  String get desktopActionPlayPause => 'Play/Pause';

  @override
  String get desktopActionDesktop => 'Desktop';

  @override
  String get desktopTelemetryTitle => 'Live Telemetry';

  @override
  String desktopBatteryCharging(int percent) {
    return 'Charging $percent%';
  }

  @override
  String desktopBatteryLevel(int percent) {
    return 'Battery $percent%';
  }

  @override
  String get desktopCpuLoad => 'CPU Load';

  @override
  String desktopMemory(int percent) {
    return 'RAM ($percent%)';
  }

  @override
  String get desktopDiskFree => 'Disk Free';

  @override
  String get desktopNetwork => 'Network';

  @override
  String desktopActiveApp(String app) {
    return 'Active app: $app';
  }

  @override
  String get desktopDefaultApp => 'Desktop';

  @override
  String desktopUptime(int hours, int minutes) {
    return 'Up ${hours}h${minutes}m';
  }

  @override
  String get desktopAudioDisplay => 'Audio & Display';

  @override
  String get desktopMutedRestore => 'Muted · Restore';

  @override
  String get desktopMuteAll => 'Mute';

  @override
  String get desktopPowerTitle => 'Power & Display';

  @override
  String get desktopPowerLock => 'Lock';

  @override
  String get desktopPowerDisplaySleep => 'Display Off';

  @override
  String get desktopPowerSleep => 'Sleep';

  @override
  String get desktopPowerReboot => 'Reboot';

  @override
  String get desktopPowerShutdown => 'Shutdown';

  @override
  String get desktopConfirmSleepTitle => 'Put computer to sleep?';

  @override
  String get desktopConfirmSleepMsg =>
      'The desktop host will pause while sleeping until woken up.';

  @override
  String get desktopConfirmRebootTitle => 'Reboot computer now?';

  @override
  String get desktopConfirmRebootMsg =>
      'Unsaved files may be lost during restart.';

  @override
  String get desktopConfirmShutdownTitle => 'Shut down computer now?';

  @override
  String get desktopConfirmShutdownMsg =>
      'The computer will go offline immediately.';

  @override
  String get desktopConfirmExec => 'Confirm';

  @override
  String get desktopClipboardTitle => 'Clipboard & Quick Actions';

  @override
  String get desktopPushClipboard => 'Send Clipboard';

  @override
  String get desktopPullClipboard => 'Get Clipboard';

  @override
  String get desktopSyncAiConfig => 'Sync Desktop AI Config';

  @override
  String get desktopMonitorWaiting => 'Establishing secure stream...';

  @override
  String get desktopMonitorTapToStart => 'Tap below to start screen monitor';

  @override
  String get desktopDirectTouchOn => 'Direct Touch: ON';

  @override
  String get desktopViewOnly => 'View Only';

  @override
  String get desktopSnapshot => 'Snapshot';

  @override
  String get desktopSnapshotSaved => 'Snapshot saved to Photos';

  @override
  String get desktopSnapshotFailed => 'Failed to save snapshot';

  @override
  String get scannerTitle => 'Scan Pairing QR';

  @override
  String get scannerPasteTooltip => 'Paste URL';

  @override
  String get scannerPasteTitle => 'Paste Pairing URL';

  @override
  String get scannerPasteHint =>
      'hsbremote://pair?... or hsbremote://desktop?...';

  @override
  String get scannerHint =>
      'Point camera at the QR code on Tanghulu TV Browser or Desktop Host';

  @override
  String scannerInvalidQr(String raw) {
    return 'Unrecognized pairing QR: $raw';
  }

  @override
  String get deviceKindAppleTv => 'Apple TV Native';

  @override
  String get deviceKindAndroidTv => 'Android TV';

  @override
  String get deviceKindBrowserTv => 'Tanghulu TV Browser';

  @override
  String get deviceKindMacAirPlay => 'Mac AirPlay';

  @override
  String get deviceKindDesktopHost => 'Desktop Host';

  @override
  String get scannerPairFailed => 'Invalid pairing data or connection failed';
}
