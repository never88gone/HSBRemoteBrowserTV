import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/iptv_models.dart';
import '../../domain/models/remote_constants.dart';
import '../protocols/screen/browser_protocol_client.dart';

/// IPTV 直播频道目录、收藏、源管理与 EPG 绑定仓库
class IPTVRepository extends ChangeNotifier {
  IPTVRepository({required this.screenClient}) {
    _sub = screenClient.inboundMessages.listen(_handleMessage);
  }

  final HSBBrowserProtocolClient screenClient;
  StreamSubscription<Map<String, dynamic>>? _sub;

  List<IPTVRemoteChannel> channels = [];
  List<IPTVRemoteChannel> favorites = [];
  List<IPTVRemoteGroup> groups = [];
  List<IPTVSourceSummary> sources = [];
  List<IPTVRemoteEPGBindingRow> epgBindings = [];
  IPTVPlaylistImportPreview? pendingPreview;
  String? currentChannelTitle;
  String? currentChannelId;
  bool isPlaying = false;
  bool wantsPlayback = false;
  String playbackSummary = '已连接 · 等待播放';
  String selectedSource = '';
  String selectedGroup = '全部';
  String searchQuery = '';
  bool isLoading = false;
  String? catalogError;
  String? statusNotice;
  Timer? _catalogTimeoutTimer;

  void _handleMessage(Map<String, dynamic> msg) {
    final action = msg['action']?.toString() ?? '';
    switch (action) {
      case 'iptv_channels':
      case 'channels_catalog':
        final rawList = msg['channels'];
        if (rawList is List) {
          channels = rawList
              .whereType<Map>()
              .map(IPTVRemoteChannel.fromPayload)
              .whereType<IPTVRemoteChannel>()
              .toList();
        }
        final rawGroups = msg['groups'];
        if (rawGroups is List) {
          groups = rawGroups
              .whereType<Map>()
              .map(IPTVRemoteGroup.fromPayload)
              .whereType<IPTVRemoteGroup>()
              .toList();
        }
        isLoading = false;
        catalogError = null;
        _catalogTimeoutTimer?.cancel();
        notifyListeners();
      case 'favorites':
      case 'sync_favorites':
        final rawFav = msg['channels'] ?? msg['favorites'];
        if (rawFav is List) {
          favorites = rawFav
              .whereType<Map>()
              .map(IPTVRemoteChannel.fromPayload)
              .whereType<IPTVRemoteChannel>()
              .toList();
          notifyListeners();
        }
      case 'iptv_sources':
        final rawSources = msg['sources'];
        if (rawSources is List) {
          sources = rawSources
              .whereType<Map>()
              .map(IPTVSourceSummary.fromPayload)
              .toList();
          notifyListeners();
        }
      case 'iptv_epg_bindings':
        final rows = msg['rows'];
        if (rows is List) {
          epgBindings = rows
              .whereType<Map>()
              .map(IPTVRemoteEPGBindingRow.fromPayload)
              .whereType<IPTVRemoteEPGBindingRow>()
              .toList();
          notifyListeners();
        }
      case 'iptv_import_preview':
        pendingPreview = IPTVPlaylistImportPreview.fromPayload(msg);
        notifyListeners();
      case 'iptv_state':
        currentChannelTitle =
            msg['title']?.toString() ?? msg['name']?.toString() ?? currentChannelTitle;
        currentChannelId = msg['id']?.toString() ?? currentChannelId;
        if (msg['playing'] is bool) {
          isPlaying = msg['playing'] as bool;
          wantsPlayback = isPlaying;
        }
        final summary = msg['summary']?.toString() ?? msg['status']?.toString();
        if (summary != null && summary.isNotEmpty) {
          playbackSummary = summary;
        }
        notifyListeners();
    }
  }

  List<IPTVRemoteChannel> get filteredChannels {
    final q = searchQuery.trim().toLowerCase();
    return channels.where((ch) {
      final matchGroup =
          selectedGroup == '全部' ||
          (selectedGroup == '收藏' && ch.isFavorite) ||
          ch.group == selectedGroup;
      final matchQuery =
          q.isEmpty ||
          ch.name.toLowerCase().contains(q) ||
          ch.group.toLowerCase().contains(q);
      return matchGroup && matchQuery;
    }).toList();
  }

  void refreshCatalog() {
    isLoading = true;
    catalogError = null;
    _catalogTimeoutTimer?.cancel();
    _catalogTimeoutTimer = Timer(const Duration(seconds: 6), () {
      if (isLoading) {
        isLoading = false;
        catalogError = '读取频道超时，请确保大屏端已打开糖葫芦 TV。';
        notifyListeners();
      }
    });
    notifyListeners();
    screenClient.sendPayload({'action': HSBActions.iptvChannels});
    screenClient.sendPayload({'action': HSBActions.iptvGetFavorites});
    screenClient.sendPayload({'action': HSBActions.iptvGetSources});
  }

  bool get currentIsFavorite {
    if (currentChannelId == null) return false;
    return channels.any((c) => c.id == currentChannelId && c.isFavorite) ||
        favorites.any((c) => c.id == currentChannelId);
  }

  void playChannel(IPTVRemoteChannel channel) {
    currentChannelTitle = channel.name;
    currentChannelId = channel.id;
    isPlaying = true;
    wantsPlayback = true;
    playbackSummary = '正在播放';
    screenClient.sendPayload({
      'action': HSBActions.iptvPlayChannel,
      'id': channel.id,
      'name': channel.name,
      if (selectedSource.isNotEmpty) 'source': selectedSource,
    });
    notifyListeners();
  }

  void playByNumber(String digits) {
    final cleaned = digits.trim();
    if (cleaned.isEmpty) return;
    currentChannelTitle = '$cleaned 台';
    currentChannelId = cleaned;
    screenClient.sendPayload({
      'action': HSBActions.iptvPlayChannel,
      'channel': cleaned,
      'id': cleaned,
      'digit': cleaned,
      if (selectedSource.isNotEmpty) 'source': selectedSource,
    });
    notifyListeners();
  }

  void channelUp() => screenClient.sendPayload({'action': HSBActions.channelUp});
  void channelDown() =>
      screenClient.sendPayload({'action': HSBActions.channelDown});
  void volumeUp() => screenClient.sendPayload({'action': HSBActions.volumeUp});
  void volumeDown() =>
      screenClient.sendPayload({'action': HSBActions.volumeDown});
  void toggleMute() =>
      screenClient.sendPayload({'action': HSBActions.toggleMute});
  void togglePlayPause() {
    wantsPlayback = !wantsPlayback;
    isPlaying = wantsPlayback;
    screenClient.sendPayload({
      'action': wantsPlayback ? HSBActions.play : HSBActions.pause,
    });
    notifyListeners();
  }

  void openEpg() => screenClient.sendPayload({'action': HSBActions.iptvEpg});
  void openChannelList() =>
      screenClient.sendPayload({'action': HSBActions.iptvChannels});
  void triggerIptvRefresh() {
    screenClient.sendPayload({'action': HSBActions.iptvRefresh});
    refreshCatalog();
  }

  void toggleCurrentFavorite() {
    final id = currentChannelId;
    if (id == null) return;
    final found = channels.where((c) => c.id == id);
    if (found.isNotEmpty) {
      toggleFavorite(found.first);
      return;
    }
    final nextFav = !currentIsFavorite;
    screenClient.sendPayload({
      'action': nextFav
          ? HSBActions.iptvAddFavorite
          : HSBActions.iptvDeleteFavorite,
      'id': id,
      if (currentChannelTitle != null) 'name': currentChannelTitle,
    });
    notifyListeners();
  }

  void setSource(String source) {
    selectedSource = source;
    selectedGroup = '全部';
    notifyListeners();
  }

  void sendDigit(int digit) =>
      screenClient.sendPayload({'action': HSBActions.digit, 'digit': digit});

  void toggleFavorite(IPTVRemoteChannel channel) {
    final nextFav = !channel.isFavorite;
    screenClient.sendPayload({
      'action': nextFav
          ? HSBActions.iptvAddFavorite
          : HSBActions.iptvDeleteFavorite,
      'id': channel.id,
      'name': channel.name,
    });
    channels = channels
        .map((c) => c.id == channel.id ? c.copyWith(isFavorite: nextFav) : c)
        .toList();
    notifyListeners();
  }

  void importSource({required String name, required String url, String? epgUrl}) {
    final reqId = const Uuid().v4();
    screenClient.sendPayload({
      'action': HSBActions.iptvImportSource,
      'requestId': reqId,
      'name': name,
      'url': url,
      if (epgUrl != null && epgUrl.trim().isNotEmpty) 'epgURL': epgUrl.trim(),
    });
    statusNotice = '已发送直播源导入请求：$name';
    notifyListeners();
  }

  void deleteSource(String name) {
    screenClient.sendPayload({
      'action': HSBActions.iptvDeleteSource,
      'name': name,
    });
    sources = sources.where((s) => s.name != name).toList();
    notifyListeners();
  }

  void refreshSource(String name) {
    screenClient.sendPayload({
      'action': HSBActions.iptvRefreshSource,
      'name': name,
    });
  }

  void setGroup(String group) {
    selectedGroup = group;
    notifyListeners();
  }

  void setQuery(String query) {
    searchQuery = query;
    notifyListeners();
  }

  void clearPreview() {
    pendingPreview = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _catalogTimeoutTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
