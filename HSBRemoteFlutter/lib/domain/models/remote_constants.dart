/// 全局协议常量、动作枚举与调优参数（对齐原 `HSBRemoteConstants.swift` 与 `HSBTVOSConnectionConstants.m`）
enum HSBRemoteMode {
  dual('dual'),
  screenOnly('screenOnly'),
  nativeOnly('nativeOnly');

  const HSBRemoteMode(this.identifier);
  final String identifier;
}

enum DPadDirection {
  up('up'),
  down('down'),
  left('left'),
  right('right');

  const DPadDirection(this.actionName);
  final String actionName;
}

enum KeyAction { press, release, tap }

enum DragState {
  began('began'),
  changed('changed'),
  ended('ended');

  const DragState(this.value);
  final String value;
}

enum SpecialKey { backspace, enter, escape, space }

enum SystemKey {
  power(15),
  home(7),
  menu(1),
  volumeUp(10),
  volumeDown(9),
  mute(102),
  playPause(11),
  up(88),
  down(89),
  left(90),
  right(91),
  select(8);

  const SystemKey(this.nativeButtonCode);
  final int nativeButtonCode;
}

enum PageAction {
  back('page_back'),
  forward('page_forward'),
  reload('page_reload'),
  home('page_home');

  const PageAction(this.actionName);
  final String actionName;
}

enum MediaAction {
  play('play'),
  pause('pause'),
  stop('stop'),
  seekRelative('seek_relative'),
  seekPercent('seek_percent'),
  setRate('set_rate'),
  toggleSubtitle('toggle_subtitle');

  const MediaAction(this.actionName);
  final String actionName;
}

abstract final class HSBRemoteConstants {
  // Bonjour / mDNS 服务类型
  static const String screenBonjourType = '_thltv._tcp';
  static const String companionBonjourType = '_companion-link._tcp';
  static const String airPlayBonjourType = '_airplay._tcp';
  static const String androidTVRemoteBonjourType = '_androidtvremote2._tcp';
  static const String desktopBonjourType = '_hsbdesktop._tcp';

  // 默认端口
  static const int screenDefaultPort = 56789;
  static const int companionDefaultPort = 49152;
  static const int airPlayDefaultPort = 7000;
  static const int androidTVDefaultPort = 6466;
  static const int androidTVPairingPort = 6467;
  static const int desktopDefaultControlPort = 56890;
  static const int desktopDefaultStreamPort = 56891;

  // 触控与滚动缩放系数
  static const double cursorScale = 5.5;
  static const double scrollScale = 3.0;
  static const double browserCursorScale = 2.35;
  static const double browserScrollScale = 1.0;

  // 虚拟触控板坐标空间
  static const double virtualSpaceSize = 1000.0;
  static const double virtualCenter = 500.0;

  // D-Pad 视觉度量
  static const double dpadOuterSize = 150.0;
  static const double dpadCenterSize = 75.0;
  static const double blinkOpacity = 0.25;
  static const int blinkDurationMs = 200;

  // 原生桥接 Channel 名称
  static const String nativeMethodChannel = 'com.nevergone.hsbremote/native';
  static const String discoveryEventChannel =
      'com.nevergone.hsbremote/discovery_events';
  static const String pskSocketEventChannel =
      'com.nevergone.hsbremote/psk_socket_events';
  static const String watchEventChannel =
      'com.nevergone.hsbremote/watch_events';
}

/// `hsbtvbrowser` 专有协议 Action 字符串常量（与 tvOS / Android TV 严格对齐）
abstract final class HSBActions {
  static const String up = 'up';
  static const String down = 'down';
  static const String left = 'left';
  static const String right = 'right';
  static const String select = 'select';
  static const String menu = 'menu';
  static const String play = 'play';
  static const String pause = 'pause';
  static const String stop = 'stop';

  static const String openPlayer = 'open_player';
  static const String closePlayer = 'close_player';
  static const String seekRelative = 'seek_relative';
  static const String seekPercent = 'seek_percent';
  static const String setRate = 'set_rate';
  static const String seekForward = 'seek_forward';
  static const String seekBackward = 'seek_backward';
  static const String seekAbsolute = 'player_seek';
  static const String toggleSubtitle = 'player_toggle_subtitle';
  static const String volumeUp = 'volume_up';
  static const String volumeDown = 'volume_down';
  static const String setVolume = 'set_volume';
  static const String toggleMute = 'toggle_mute';
  static const String switchAudioTrack = 'switch_audio_track';

  static const String openUrl = 'open_url';
  static const String pageBack = 'page_back';
  static const String pageForward = 'page_forward';
  static const String pageReload = 'page_reload';
  static const String pageHome = 'page_home';

  static const String updateHomeJson = 'update_home_json';
  static const String executeJS = 'execute_js';
  static const String pdfDraw = 'pdf_draw';
  static const String showMenu = 'show_menu';
  static const String cursorMode = 'cursor_mode';
  static const String zoom = 'zoom';

  static const String macTap = 'mac_tap';
  static const String macPan = 'mac_pan';
  static const String macScroll = 'mac_scroll';
  static const String macDrag = 'mac_drag';

  static const String iptvGetFavorites = 'get_favorites';
  static const String iptvPlayChannel = 'play_channel';
  static const String iptvAddFavorite = 'add_favorite';
  static const String iptvDeleteFavorite = 'delete_favorite';
  static const String iptvEpg = 'iptv_epg';
  static const String iptvChannels = 'iptv_channels';
  static const String iptvRefresh = 'iptv_refresh';
  static const String iptvImportSource = 'iptv_import_source';
  static const String iptvImportEPG = 'iptv_import_epg';
  static const String iptvFileChunk = 'iptv_file_chunk';
  static const String iptvGetSources = 'iptv_get_sources';
  static const String iptvDeleteSource = 'iptv_delete_source';
  static const String iptvRefreshSource = 'iptv_refresh_source';
  static const String channelUp = 'channel_up';
  static const String channelDown = 'channel_down';
  static const String digit = 'digit';

  static const String translate = 'translate';
  static const String translateBlocks = 'translate_blocks';
  static const String translationResult = 'translation_result';
  static const String translationBlocksResult = 'translation_blocks_result';

  static const String syncProgress = 'sync_progress';
  static const String syncFavorites = 'sync_favorites';
}

/// PDF 实时涂鸦绘制常量
abstract final class HSBDrawConstants {
  static const String typeClear = 'clear';
  static const String typeUndo = 'undo';
  static const String typeEraser = 'eraser';
  static const String typeBegan = 'began';
  static const String typeMoved = 'moved';
  static const String typeChanged = 'changed';
  static const String typeEnded = 'ended';

  static const String colorRed = '#FF0000';
  static const String colorBlue = 'blue';
  static const String colorGreen = 'green';
  static const String colorYellow = 'yellow';
  static const String colorWhite = 'white';
  static const String colorBlack = 'black';
}
