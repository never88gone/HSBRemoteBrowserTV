// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '糖葫芦遥控器';

  @override
  String get launchTagline => '全场景无线遥控与端侧 AI 交互中枢';

  @override
  String get commonBack => '返回';

  @override
  String get commonCancel => '取消';

  @override
  String get commonConfirm => '确认';

  @override
  String get commonConnect => '连接';

  @override
  String get commonDelete => '删除';

  @override
  String get commonOk => '确定';

  @override
  String get commonRetry => '重试';

  @override
  String get commonSave => '保存';

  @override
  String get commonSwitch => '切换';

  @override
  String get commonGotIt => '我知道了';

  @override
  String get commonNotNow => '暂不扫码';

  @override
  String get commonOffline => '未连接';

  @override
  String get commonReady => '已连接';

  @override
  String get commonLinking => '连接中...';

  @override
  String get commonClose => '关闭';

  @override
  String get commonGenerate => '生成中...';

  @override
  String get homeQuickControlCenter => '全能大屏快捷控制台';

  @override
  String get homeOpenDualRemote => '进入双栏全能遥控台';

  @override
  String get homeScanQr => '扫码连大屏';

  @override
  String get homeAiChat => 'AI 人物对话';

  @override
  String get homeAiModels => '模型中心';

  @override
  String get homeSettings => '系统设置';

  @override
  String get homeDevicesTitle => '大屏与桌面终端';

  @override
  String homeDevicesAvailable(int count) {
    return '$count 台可用';
  }

  @override
  String get homeScanningHint => '正在搜索周边 Apple TV、Windows / Mac 桌面宿主与大屏设备...';

  @override
  String get homeScanningSubHint =>
      '请确认所有设备接入同一 Wi-Fi；也可直接点击上方「进入双栏全能遥控台」或点击「扫码连大屏」。';

  @override
  String get homeConnectByIp => '手动输入 IP 连接';

  @override
  String get homeWearableHardware => '穿戴联动与硬件设置';

  @override
  String homeWearableSummary(int count, int target) {
    return '穿戴中枢 · 互动 $count/$target · 大屏应用与雷达';
  }

  @override
  String get homeDeviceType => '设备类型';

  @override
  String get homeDesktopHostPort => '桌面宿主 (56890)';

  @override
  String get homeMacAirPlayPort => 'Mac 隔空播放 (7000)';

  @override
  String get homeIpAddress => 'IP 地址';

  @override
  String get homeIpHint => '例如 192.168.1.50';

  @override
  String get homePort => '端口';

  @override
  String get remoteTabMain => '遥控';

  @override
  String get remoteTabApps => '应用生态';

  @override
  String get remoteTabSystem => '系统';

  @override
  String get remoteTabTouch => '触控';

  @override
  String get remoteTabIptv => 'IPTV';

  @override
  String get remoteTabPdf => '演讲';

  @override
  String remoteStatusTv(String status) {
    return '大屏: $status';
  }

  @override
  String remoteStatusSys(String status) {
    return '系统: $status';
  }

  @override
  String get remotePairPrompt => '尚未连接大屏？点击扫描电视二维码秒级连接';

  @override
  String get remotePairReconnecting => '大屏连接中... 点击重新扫码';

  @override
  String get remotePairCodeHint => '请输入电视或电脑屏幕上显示的配对码';

  @override
  String get remotePairSubmit => '提交配对';

  @override
  String get remoteSeekBack10 => '快退 10s';

  @override
  String get remoteSeekForward10 => '快进 10s';

  @override
  String get remotePlayPauseLines => '播放 /\n暂停';

  @override
  String get remoteHome => '桌面';

  @override
  String get remoteMute => '静音';

  @override
  String get remoteSleep => '待机';

  @override
  String get remoteWake => '开机';

  @override
  String get remoteVolDown => '音量 -';

  @override
  String get remoteVolUp => '音量 +';

  @override
  String get remoteManageReconnect => '重新连接';

  @override
  String get remoteManageRescan => '重新扫码';

  @override
  String get remoteManageDisconnect => '断开并清除配对';

  @override
  String get keyboardTitle => '输入文字并实时发送到目标设备';

  @override
  String get keyboardDel => '退格';

  @override
  String get keyboardSpace => '空格';

  @override
  String get keyboardEnter => '回车';

  @override
  String get keyboardHint => '在此键入内容发送至当前焦点…';

  @override
  String get touchpadSystemHint => '系统触控模式 · 滑动切焦点 · 轻点确认';

  @override
  String get touchpadCursorHint => '单指滑动光标 · 双指无级滚动';

  @override
  String get touchpadModeSystem => '系统接管';

  @override
  String get touchpadModeCursor => '大屏光标';

  @override
  String get touchpadNavBack => '后退';

  @override
  String get touchpadNavForward => '前进';

  @override
  String get touchpadNavReload => '刷新';

  @override
  String get touchpadNavHome => '主页';

  @override
  String get touchpadNavZoom => '放大';

  @override
  String get touchpadLeftClick => '左键点击';

  @override
  String get touchpadRightBack => '右键 / 返回';

  @override
  String get appsEcosystemHeader => '糖葫芦大屏专属生态';

  @override
  String get appsEcosystemTag => '同一连接 · 秒级直达';

  @override
  String get appsSystemHeader => 'Apple TV 常用与系统应用';

  @override
  String get appBrowserName => '糖葫芦浏览器';

  @override
  String get appBrowserSub => '4K WebKit 网页极清冲浪 · 5.5x 触控微操';

  @override
  String get appTvName => '糖葫芦 TV';

  @override
  String get appTvSub => '客厅电视直播流 · EPG 电子节目单 · 毫秒换台';

  @override
  String get appPdfName => '糖葫芦 PDF';

  @override
  String get appPdfSub => '商务大屏演说 · 无线幻灯片翻页 · 激光笔批注';

  @override
  String get appAppleTvSub => '影视流媒体与影视库';

  @override
  String get appStoreSub => '大屏电视应用商店';

  @override
  String get appSettingsName => '系统设置';

  @override
  String get appSettingsSub => 'tvOS 设备核心配置';

  @override
  String get appMusicSub => '无损高保真客厅音乐';

  @override
  String get appYoutubeSub => '全球视频精选';

  @override
  String get appPhotosName => '照片';

  @override
  String get appPhotosSub => '4K 幻灯片与家庭影集';

  @override
  String get guideBrowserTitle => '糖葫芦浏览器专属大屏控制';

  @override
  String get guideBrowserSub => '扫描电视专属二维码，开启网页光标微操与同传';

  @override
  String get guideBrowserStep1Title => '打开电视端【糖葫芦浏览器】';

  @override
  String get guideBrowserStep1Detail =>
      '使用电视遥控器在 Apple TV 或 Android TV 打开应用，进入主界面。';

  @override
  String get guideBrowserStep2Title => '调出配对二维码';

  @override
  String get guideBrowserStep2Detail => '在首页左侧边栏或设置页中打开【糖葫芦遥控器】配对二维码。';

  @override
  String get guideBrowserStep3Title => '手机对准扫码秒连';

  @override
  String get guideBrowserStep3Detail =>
      '点击下方【扫描电视二维码】，对准大屏即可建立 TLS 1.2 PSK 加密通道。';

  @override
  String get guideBrowserPrimary => '扫描电视二维码';

  @override
  String get guideSystemTitle => 'TV 原生系统遥控配对';

  @override
  String get guideSystemSub => '支持全局控制电视桌面、音量、系统按键与各大 App';

  @override
  String get guideSystemStep1Title => '保持同一家庭 Wi-Fi 网络';

  @override
  String get guideSystemStep1Detail =>
      '确保手机与 Apple TV / Android TV 连接在同一局域网 Wi-Fi 下。';

  @override
  String get guideSystemStep2Title => '查看电视屏幕上的配对码';

  @override
  String get guideSystemStep2Detail =>
      'Apple TV 弹出 4 位数字 PIN 码；Android TV 弹出 6 位十六进制配对码。';

  @override
  String get guideSystemStep3Title => '输入配对码即可永久绑定';

  @override
  String get guideSystemStep3Detail => '在手机弹出的输入框中输入验证码，一次配对后续永久自动免密连接。';

  @override
  String get guideSystemPrimary => '连接并等待输入配对码';

  @override
  String get iptvImportTitle => '导入 M3U / IPTV 直播源';

  @override
  String get iptvSourceName => '源名称';

  @override
  String get iptvM3uUrl => 'M3U 订阅链接';

  @override
  String get iptvEpgUrl => 'EPG 节目单地址（可选）';

  @override
  String get iptvImportBtn => '导入';

  @override
  String get iptvManageSources => '管理频道源与节目单';

  @override
  String get iptvAddSource => '+ 导入源';

  @override
  String get iptvNoSources => '暂无已同步直播源，点击右上角「+ 导入源」添加 M3U 订阅链接。';

  @override
  String iptvChannelCount(int count) {
    return '$count 个频道';
  }

  @override
  String get iptvSelectChannel => '请从频道目录选台';

  @override
  String get iptvConnectToBrowse => '连接电视后即可选台';

  @override
  String get iptvTvOffline => '未连接电视';

  @override
  String get iptvTowerChannel => '频道 CH';

  @override
  String get iptvTowerVolume => '音量 VOL';

  @override
  String get iptvMute => '静音';

  @override
  String get iptvPlay => '播放';

  @override
  String get iptvPause => '暂停';

  @override
  String get iptvEpg => '节目单';

  @override
  String get iptvList => '电视列表';

  @override
  String get iptvRefresh => '刷新';

  @override
  String get iptvFavorites => '收藏频道';

  @override
  String get iptvFavoritesEmpty => '在电视端或下方频道目录中收藏频道，即可一键直达。';

  @override
  String get iptvDirectoryTitle => '频道目录';

  @override
  String get iptvGroupAll => '全部';

  @override
  String get iptvSearchHint => '搜索频道';

  @override
  String get iptvNoMatching => '暂无匹配频道。可检查电视端播放列表或更换搜索条件。';

  @override
  String get iptvConnectToLoad => '连接电视后可查看频道。';

  @override
  String get iptvLoadTimeout => '读取频道超时，请确保大屏端已打开糖葫芦 TV。';

  @override
  String get iptvRetry => '重试读取频道';

  @override
  String get iptvNumberPad => '数字选台';

  @override
  String get iptvEnterChannelNum => '输入台号';

  @override
  String iptvAutoSwitchHint(String digits) {
    return '$digits  ·  2 秒后自动切换';
  }

  @override
  String get iptvWaitingPlay => '已连接 · 等待播放';

  @override
  String get iptvPlayingNow => '正在播放';

  @override
  String iptvChannelUnit(String digits) {
    return '$digits 台';
  }

  @override
  String get pdfPrevPage => '上一页';

  @override
  String get pdfNextPage => '下一页';

  @override
  String get pdfJumpFirst => '跳转首页';

  @override
  String get pdfUndo => '撤销标注';

  @override
  String get pdfClear => '清空画布';

  @override
  String get pdfJumpLast => '跳转尾页';

  @override
  String get pdfLaserTitle => '激光笔与涂鸦板';

  @override
  String get pdfWideLaserTitle => '16:9 大屏同步激光笔与画板';

  @override
  String get pdfLinked => '已直连';

  @override
  String get pdfOffline => '待连大屏';

  @override
  String get pdfLaserActive => '激光聚光中';

  @override
  String get pdfPermanentInk => '标注笔迹同步';

  @override
  String pdfStrokeStats(int count, int width) {
    return '已绘 $count 笔 · 线宽 ${width}pt';
  }

  @override
  String get pdfBrushSettings => '笔迹色盘与粗细';

  @override
  String get pdfLaserModeLabel => '激光实时聚光模式';

  @override
  String get pdfInkModeLabel => '大屏笔迹永久标注';

  @override
  String get pdfTimerLabel => '演讲计时器';

  @override
  String get pdfCanvasHint => '在区域内滑动实时在大屏上标注或聚光';

  @override
  String get settingsTitle => '系统设置';

  @override
  String get settingsSectionAi => 'AI 智能与自动化引擎';

  @override
  String get settingsModelCenter => 'AI 模型中心';

  @override
  String get settingsModelCenterSub => '自定义 API & 端侧模型目录';

  @override
  String get settingsAiLab => '端侧大模型实验室';

  @override
  String get settingsAiLabSub => '同声传译 · 控屏 · 管家实测';

  @override
  String get settingsSectionLang => '语言与交互偏好';

  @override
  String get settingsAppLanguage => '应用语言';

  @override
  String get settingsFollowSystem => '跟随系统';

  @override
  String get settingsSrcLang => '翻译源语言';

  @override
  String get settingsDstLang => '翻译目标语言';

  @override
  String get settingsAutoDetect => '自动检测';

  @override
  String get settingsPickSrcTitle => '选择翻译源语言';

  @override
  String get settingsPickDstTitle => '选择翻译目标语言';

  @override
  String get settingsSectionAbout => '系统信息与支持';

  @override
  String get settingsOpenSource => '第三方开源组件';

  @override
  String get settingsPrivacy => '隐私政策';

  @override
  String get settingsContact => '联系我们';

  @override
  String get settingsAbout => '关于我们';

  @override
  String get aiModelsTitle => 'AI 模型中心';

  @override
  String get aiModelsApiConfig => 'API配置';

  @override
  String get aiModelsAddModel => '添加模型';

  @override
  String get aiModelsSectionEngine => 'AI 引擎与翻译配置';

  @override
  String get aiModelsActiveEngine => '当前运行 AI 引擎';

  @override
  String get aiModelsEngineBuiltIn => '内置端侧智能引擎 (开箱即用)';

  @override
  String aiModelsEngineCustom(String model) {
    return '自定义 API · $model';
  }

  @override
  String get aiModelsCustomApi => '自定义大模型 API 模式';

  @override
  String get aiModelsCustomApiSub =>
      '开启后直连局域网或云端 API (Ollama/LMStudio/DeepSeek)，免下载几百兆文件。点击配置。';

  @override
  String get aiModelsNativeTrans => '使用系统原生翻译框架';

  @override
  String get aiModelsNativeTransSub => '开启后，翻译将优先调用系统原生翻译能力，本地大模型仅用于 JS 脚本生成。';

  @override
  String get aiModelsSectionCatalog => '通用端侧大模型 (翻译与 JS 生成共用)';

  @override
  String get aiModelsDownload => '下载';

  @override
  String aiModelsDownloadHint(String name, String size) {
    return '模型 $name ($size) 下载能力在桌面宿主端托管';
  }

  @override
  String get aiModelsAddHint => '跨平台端默认推荐通过「API 配置」接入局域网 Ollama / 云端模型';

  @override
  String get aiModelsConfigTitle => '自定义大模型 API 配置';

  @override
  String get aiModelsConfigSub =>
      '支持 Ollama / LMStudio / DeepSeek / OpenAI 兼容接口';

  @override
  String get aiModelsPresetLabel => '提供商预设';

  @override
  String get aiModelsEndpointLabel => 'API Endpoint';

  @override
  String get aiModelsModelLabel => 'Model 名称';

  @override
  String get aiModelsKeyLabel => 'API Key（加密存储）';

  @override
  String get aiModelsSaveBtn => '保存配置';

  @override
  String get aiModelsSavedToast => '已安全保存大模型 API 配置';

  @override
  String aiModelsSyncedFrom(String name) {
    return '已从桌面端「$name」同步配置';
  }

  @override
  String get aiLabTitle => '端侧大模型实验室';

  @override
  String get aiAssistantTitle => 'AI 智能助手';

  @override
  String get aiLabEngineReadyBuiltIn => '内置端侧智能引擎就绪（无需下载，秒级响应）';

  @override
  String aiLabEngineReadyCustom(String model) {
    return '自定义大模型 API 就绪（$model）';
  }

  @override
  String get aiLabTabTranslate => '同声传译';

  @override
  String get aiLabTabControl => '电视控制';

  @override
  String get aiLabTabAssistant => '智能管家';

  @override
  String aiLabFrom(String lang) {
    return '源: $lang';
  }

  @override
  String aiLabTo(String lang) {
    return '目标: $lang';
  }

  @override
  String get aiLabPromptTrans1 => '翻译: \'今晚月色真美\'';

  @override
  String get aiLabPromptTrans2 => '翻译: \'人工智能指引未来\'';

  @override
  String get aiLabPromptTrans3 => '翻译: \'祝你旅途愉快\'';

  @override
  String get aiLabPromptCtrl1 => '打开糖葫芦浏览器';

  @override
  String get aiLabPromptCtrl2 => '把音量调大两格';

  @override
  String get aiLabPromptCtrl3 => '帮我静音并暂停';

  @override
  String get aiLabPromptAsst1 => '推荐一部科幻电影';

  @override
  String get aiLabPromptAsst2 => '如何扫码连接大屏？';

  @override
  String get aiLabPromptAsst3 => '总结电视端功能';

  @override
  String get aiLabInputHint => '在此处输入需要进行端侧 AI 同声传译的中文或英文内容...';

  @override
  String get aiLabStartBtn => '开始 AI 生成';

  @override
  String get aiLabDisclaimer => '注：AI 生成内容由端侧模型输出，仅供参考。';

  @override
  String aiLabEmptyChatHint(String name) {
    return '点击上方快捷指令或输入内容向 $name 提问';
  }

  @override
  String get aiLabChatInputHint => '输入消息...';

  @override
  String get watchPageTitle => '穿戴联动与硬件中枢';

  @override
  String get watchHintIos => '在使用手表遥控时保持此应用在前台运行';

  @override
  String get watchHintOther => '在局域网内保持手机与大屏处于同一 Wi-Fi';

  @override
  String get watchSyncEngineIos => ' 穿戴设备运动同步引擎';

  @override
  String get watchSyncEngineOther => '跨平台无线协同引擎';

  @override
  String get watchTvLinkTitle => 'TV 硬件设备直连';

  @override
  String watchTvLinkConnected(String name) {
    return '已连接 · $name';
  }

  @override
  String get watchTvLinkOffline => '未连接 · 点击查看配对指引';

  @override
  String get watchLatestAction => '最终判定体感动作';

  @override
  String watchActionsProgress(int count, int target) {
    return '互动 $count/$target';
  }

  @override
  String get watchWaitingSignal => '等待下一次挥手 / 点击 / 按键信号…';

  @override
  String get watchGoalDialogTitle => '设定每日交互目标';

  @override
  String get watchGoalDialogDesc => '记录每天手表手势与伴侣交互的活跃度目标。';

  @override
  String get watchGoalSave => '保存目标';

  @override
  String get watchGesturesTitleIos => 'Apple Watch 智能手势与感知';

  @override
  String get watchGesturesTitleOther => '局域网低延迟直连指标';

  @override
  String get watchActive => '实时协同中';

  @override
  String get watchMetricLatency => '手势延迟';

  @override
  String get watchMetricProtocol => '信令协议';

  @override
  String get watchMetricSync => '大屏联动';

  @override
  String get watchMetricFull => '全功能';

  @override
  String get watchGesturesDescIos => '支持通过手表数码表冠平滑换台、抬腕双击确认、轻微晃动刷新大屏。';

  @override
  String get watchGesturesDescOther =>
      '支持 Android 原生 BouncyCastle TLS 1.2 PSK 直连大屏、NsdManager 自动雷达发现。';

  @override
  String get watchEcosystemTitle => '大屏协同应用矩阵';

  @override
  String get watchQuickLaunch => '一键直通';

  @override
  String get watchRadarTitle => 'mDNS 零配置自动雷达发现';

  @override
  String get watchRadarDesc => '支持 Apple TV、Windows / Mac 桌面宿主及糖葫芦 TV/Browser。';

  @override
  String get macAirPlayDirect => '隔空播放直连';

  @override
  String get macPlayingStatus => '正在播放媒体 · macOS 系统原生音频直推';

  @override
  String get macIdleStatus => 'macOS 原生隔空播放媒体控制';

  @override
  String get macZeroInstallHint => 'macOS 原生隔空播放接收器直连 · 100% 免装软件';

  @override
  String get macHelpTitle => 'macOS 原生隔空播放直连';

  @override
  String get macHelpBody =>
      '请在目标 Mac 开启系统自带接收功能：\n\n打开【系统设置】→【通用】→【隔空播放与接力】→ 开启【隔空播放接收器】即可无线控制多媒体、曲目与音量。';

  @override
  String desktopHostLinked(String os) {
    return '$os 宿主已连接';
  }

  @override
  String get desktopTabTouch => '触控';

  @override
  String get desktopTabKeys => '遥控';

  @override
  String get desktopTabPanel => '面板';

  @override
  String get desktopTabView => '监控';

  @override
  String get desktopTabChat => '对话';

  @override
  String get desktopTrackpadHint => '电脑触控板 · 单指移动/点击 · 双指滚动/右键';

  @override
  String get desktopActionBack => '返回';

  @override
  String get desktopActionPlayPause => '播放/暂停';

  @override
  String get desktopActionDesktop => '显示桌面';

  @override
  String get desktopTelemetryTitle => '实时硬件遥测';

  @override
  String desktopBatteryCharging(int percent) {
    return '充电中 $percent%';
  }

  @override
  String desktopBatteryLevel(int percent) {
    return '电量 $percent%';
  }

  @override
  String get desktopCpuLoad => 'CPU 负载';

  @override
  String desktopMemory(int percent) {
    return '内存 ($percent%)';
  }

  @override
  String get desktopDiskFree => '主磁盘剩余';

  @override
  String get desktopNetwork => '实时网络';

  @override
  String desktopActiveApp(String app) {
    return '前台应用：$app';
  }

  @override
  String get desktopDefaultApp => '桌面';

  @override
  String desktopUptime(int hours, int minutes) {
    return '运行 ${hours}h${minutes}m';
  }

  @override
  String get desktopAudioDisplay => '音频与显示控制';

  @override
  String get desktopMutedRestore => '已静音 · 恢复';

  @override
  String get desktopMuteAll => '一键静音';

  @override
  String get desktopPowerTitle => '电源与屏幕管控';

  @override
  String get desktopPowerLock => '锁屏';

  @override
  String get desktopPowerDisplaySleep => '熄屏';

  @override
  String get desktopPowerSleep => '睡眠';

  @override
  String get desktopPowerReboot => '重启';

  @override
  String get desktopPowerShutdown => '关机';

  @override
  String get desktopConfirmSleepTitle => '确认让电脑进入睡眠？';

  @override
  String get desktopConfirmSleepMsg => '进入睡眠后桌面宿主会暂停响应，唤醒后可继续使用。';

  @override
  String get desktopConfirmRebootTitle => '确认立即重启电脑？';

  @override
  String get desktopConfirmRebootMsg => '重启过程中所有未保存的文件可能丢失，确定继续吗？';

  @override
  String get desktopConfirmShutdownTitle => '确认立即关闭电脑？';

  @override
  String get desktopConfirmShutdownMsg => '关机后电脑将彻底离线，请确认无未保存的重要任务。';

  @override
  String get desktopConfirmExec => '确认执行';

  @override
  String get desktopClipboardTitle => '剪贴板同步与快捷指令';

  @override
  String get desktopPushClipboard => '发送手机剪贴板';

  @override
  String get desktopPullClipboard => '拉取电脑剪贴板';

  @override
  String get desktopSyncAiConfig => '一键同步桌面端 AI 模型配置';

  @override
  String get desktopMonitorWaiting => '正在建立安全画面流…';

  @override
  String get desktopMonitorTapToStart => '点击下方按钮开启实时屏幕监控';

  @override
  String get desktopDirectTouchOn => '直接触控：开';

  @override
  String get desktopViewOnly => '仅查看模式';

  @override
  String get desktopSnapshot => '快照';

  @override
  String get desktopSnapshotSaved => '已保存高清桌面快照到相册';

  @override
  String get desktopSnapshotFailed => '保存失败';

  @override
  String get scannerTitle => '扫码配对设备';

  @override
  String get scannerPasteTooltip => '手动输入链接';

  @override
  String get scannerPasteTitle => '手动粘贴配对链接';

  @override
  String get scannerPasteHint =>
      'hsbremote://pair?... 或 hsbremote://desktop?...';

  @override
  String get scannerHint => '请将取景框对准电视端「糖葫芦浏览器」或电脑端「桌面宿主」屏幕上的配对二维码';

  @override
  String scannerInvalidQr(String raw) {
    return '未识别的配对二维码：$raw';
  }

  @override
  String get deviceKindAppleTv => 'Apple TV 原生';

  @override
  String get deviceKindAndroidTv => 'Android TV';

  @override
  String get deviceKindBrowserTv => '糖葫芦大屏浏览器';

  @override
  String get deviceKindMacAirPlay => 'Mac 隔空播放';

  @override
  String get deviceKindDesktopHost => '桌面宿主';

  @override
  String get scannerPairFailed => '配对参数不完整或连接失败，请重试';

  @override
  String get settingsOpenSourceSub => 'Flutter · BouncyCastle · cryptography 等';

  @override
  String get settingsVersionLabel => '糖葫芦遥控器 版本';

  @override
  String get settingsFooterArchitecture => '跨平台 Flutter 响应式引擎 · 双端双栏自适应';

  @override
  String get langNameChinese => '中文';

  @override
  String get langNameEnglish => '英文';

  @override
  String get langNameJapanese => '日文';

  @override
  String get langNameKorean => '韩文';

  @override
  String get langNameFrench => '法文';

  @override
  String get langNameGerman => '德文';

  @override
  String get langNameSpanish => '西班牙文';

  @override
  String get langNameRussian => '俄文';

  @override
  String get contactIntroTitle => '官方支持与社区交流';

  @override
  String get contactIntroSub => '欢迎提交建议、tvOS 浏览器反馈或参与开源生态共建。';

  @override
  String get contactOfficialWebsite => '官方网站';

  @override
  String get contactTelegramGroup => 'Telegram 交流群';

  @override
  String get contactSupportEmail => '客服与商务邮箱';

  @override
  String get contactGitHubRepo => 'GitHub 开源仓库';

  @override
  String get contactFooterHint => '点击上方任一联系方式可直接打开浏览器或快速复制到剪贴板。';

  @override
  String contactCopiedToast(String value) {
    return '已复制到剪贴板：$value';
  }

  @override
  String get contactAlertAddressLabel => '联系方式';

  @override
  String get contactCopyAddress => '复制地址';

  @override
  String get aboutTagline => '腕间与手掌间的智慧交互伴侣';

  @override
  String aboutVersionBadge(String version) {
    return '版本 $version';
  }

  @override
  String get aboutVersionCopied => '版本号已复制到剪贴板';

  @override
  String get aboutCopyright => 'Copyright © 2026 THL. All rights reserved.';

  @override
  String get aboutHighlightsHeader => '核心架构与特性';

  @override
  String get aboutFeature1Title => '双模智能协议融合引擎';

  @override
  String get aboutFeature1Detail =>
      '支持 Apple TV 原生硬件直连配对、Android TV、Mac 无感媒体控制及大屏糖葫芦浏览器专线。';

  @override
  String get aboutFeature2Title => '端侧与云端 AI 智能协同';

  @override
  String get aboutFeature2Detail => '支持本地/局域网自定义大模型 API 与实时双语字幕同传，保护个人隐私零云端泄漏。';

  @override
  String get aboutFeature3Title => '双平台宽幅双栏自适应';

  @override
  String get aboutFeature3Detail =>
      'Flutter 跨平台响应式双栏布局，覆盖 Android 与 iOS，折叠单手与展开双屏皆流畅。';

  @override
  String get aboutLocalFirstTitle => '纯本地网络直连与隐私承诺';

  @override
  String get aboutLocalFirstDetail => '无账号追踪、无行为埋点，控制指令 100% 留存本地局域网。';

  @override
  String get privacyBannerTitle => '糖葫芦遥控器（Tanghulu Remote）隐私政策';

  @override
  String get privacyBannerSub => '全本地执行、零服务器采集、保护每一条隐私记录';

  @override
  String get privacyClause1Title => '1. 数据收集与使用';

  @override
  String get privacyClause1Body =>
      '本应用主要作为外围设备的遥控和体感数据采集工具。我们郑重承诺，本应用不会收集、存储或上传您的任何个人身份信息与隐私。\n所有的控制通信（如控制指令）仅在您的本地局域网内进行设备间的直接传输。';

  @override
  String get privacyClause2Title => '2. 权限说明';

  @override
  String get privacyClause2Body =>
      '• 本地网络权限：仅用于发现并连接局域网内的智能电视或大屏设备。\n• 相机权限：仅用于扫描大屏配对二维码建立加密连接。\n• 麦克风与语音权限：仅在您主动使用语音助手时在本地识别指令。';

  @override
  String get privacyClause3Title => '3. 信息共享';

  @override
  String get privacyClause3Body => '我们不会与任何第三方分享您的数据，所有数据均只在本地实时处理。';

  @override
  String get privacyClause4Title => '4. 联系我们';

  @override
  String get privacyClause4Body => '如有任何问题，可在设置界面通过「联系我们」联系官方开发者支持。';

  @override
  String ossBannerHeader(int count) {
    return '已深度集成的开源引擎与核心组件 (共 $count 项)';
  }

  @override
  String get ossBannerSub => '遵循开源软件许可协议，为大屏通信、跨平台界面与加密通道提供底层支撑。';

  @override
  String get ossLicenseDetailsTitle => '许可证声明详情';

  @override
  String get ossAuthorLabel => '贡献者';

  @override
  String get ossVisitProject => '前往项目主页';

  @override
  String get ossDone => '完成';

  @override
  String get ossSummaryFlutter =>
      'Google 跨平台高性能 UI 工具包，驱动 Android 与 iOS 双端统一体验。';

  @override
  String get ossSummaryBouncyCastle =>
      '成熟可靠的 Java TLS 1.2 PSK 与密码学引擎，保障 Android 与大屏直连安全。';

  @override
  String get ossSummaryProvider => 'Flutter 推荐的轻量响应式状态管理与依赖注入库。';

  @override
  String get ossSummaryCryptography =>
      '提供 ChaCha20-Poly1305、Ed25519/X25519 等现代端到端加密算法实现。';

  @override
  String get ossSummaryPointyCastle =>
      '纯 Dart 密码学算法库，支撑 SRP-6a 与 RSA-2048 证书本地生成。';

  @override
  String get ossSummaryHttp => 'Dart 官方跨平台异步 HTTP 客户端，支撑自定义大模型 API 与网络请求。';

  @override
  String get ossSummaryMobileScanner =>
      '基于原生 CameraX / AVFoundation 的高性能跨平台二维码识别引擎。';

  @override
  String get ossSummarySharedPrefs => '跨平台轻量级本地键值持久化存储组件，保存语言偏好与配置。';

  @override
  String get ossSummarySecureStorage =>
      '依托 Android Keystore 与 iOS Keychain 的加密安全存储，守护配对密钥。';

  @override
  String get touchpadDraggingHint => '正在拖拽窗口 / 文本（松开完成）';

  @override
  String get touchpadMiddleClick => '中键';

  @override
  String get touchpadKeyboard => '键盘';

  @override
  String get desktopKeyUndo => '撤销';

  @override
  String get desktopKeyCopy => '复制';

  @override
  String get desktopKeyPaste => '粘贴';
}
