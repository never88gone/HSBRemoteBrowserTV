/// IPTV 直播频道、分组、EPG 绑定与导入预览模型（对齐 `ModernIPTVModels.swift`）
class IPTVRemoteChannel {
  const IPTVRemoteChannel({
    required this.id,
    required this.name,
    this.group = '',
    this.number,
    this.isFavorite = false,
    this.programTitle,
    this.programTimeRange,
  });

  final String id;
  final String name;
  final String group;
  final int? number;
  final bool isFavorite;
  final String? programTitle;
  final String? programTimeRange;

  IPTVRemoteChannel copyWith({bool? isFavorite}) => IPTVRemoteChannel(
    id: id,
    name: name,
    group: group,
    number: number,
    isFavorite: isFavorite ?? this.isFavorite,
    programTitle: programTitle,
    programTimeRange: programTimeRange,
  );

  static IPTVRemoteChannel? fromPayload(Map<dynamic, dynamic> payload) {
    final id = (payload['id'] ?? '').toString();
    final name = (payload['name'] ?? '').toString();
    if (id.isEmpty || name.isEmpty) return null;
    final program = payload['program'];
    return IPTVRemoteChannel(
      id: id,
      name: name,
      group: (payload['group'] ?? '').toString(),
      number: (payload['number'] as num?)?.toInt(),
      isFavorite: payload['favorite'] as bool? ?? false,
      programTitle: program is Map ? program['title'] as String? : null,
      programTimeRange: program is Map ? program['timeRange'] as String? : null,
    );
  }
}

class IPTVRemoteGroup {
  const IPTVRemoteGroup({required this.name, required this.count});

  final String name;
  final int count;

  static IPTVRemoteGroup? fromPayload(Map<dynamic, dynamic> payload) {
    final name = (payload['name'] ?? '').toString();
    if (name.isEmpty) return null;
    return IPTVRemoteGroup(
      name: name,
      count: (payload['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class IPTVSourceSummary {
  const IPTVSourceSummary({
    required this.name,
    required this.url,
    this.channelCount = 0,
    this.epgURL = '',
  });

  final String name;
  final String url;
  final int channelCount;
  final String epgURL;

  factory IPTVSourceSummary.fromPayload(Map<dynamic, dynamic> payload) =>
      IPTVSourceSummary(
        name: (payload['name'] ?? '').toString(),
        url: (payload['url'] ?? '').toString(),
        channelCount: (payload['channelCount'] as num?)?.toInt() ?? 0,
        epgURL: (payload['epgURL'] ?? payload['epgUrl'] ?? '').toString(),
      );
}

class IPTVRemoteEPGBindingRow {
  const IPTVRemoteEPGBindingRow({
    required this.id,
    required this.name,
    required this.group,
    required this.state,
    this.targetID,
    this.targetName = '',
  });

  final String id;
  final String name;
  final String group;
  final String state;
  final String? targetID;
  final String targetName;

  String get stateLabel => switch (state) {
    'manual' => '手动匹配：$targetName',
    'disabled' => '已关闭节目单',
    'invalid' => '绑定失效：$targetName',
    'matched' => '自动匹配：$targetName',
    'id_unmatched' => '节目单 ID 未匹配',
    _ => '尚未匹配',
  };

  static IPTVRemoteEPGBindingRow? fromPayload(Map<dynamic, dynamic> payload) {
    final id = payload['id'] as String?;
    final name = payload['name'] as String?;
    if (id == null || name == null) return null;
    return IPTVRemoteEPGBindingRow(
      id: id,
      name: name,
      group: payload['group'] as String? ?? '',
      state: payload['state'] as String? ?? 'unmatched',
      targetID: payload['targetID'] as String?,
      targetName: payload['targetName'] as String? ?? '',
    );
  }
}

class IPTVPlaylistImportPreview {
  const IPTVPlaylistImportPreview({
    required this.requestID,
    required this.sourceName,
    required this.originalEntryCount,
    required this.channelCount,
    required this.filteredEntryCount,
    required this.groupCount,
    this.sampleChannels = const [],
    this.epgURLCandidate,
    this.epgWasExplicit = false,
  });

  final String requestID;
  final String sourceName;
  final int originalEntryCount;
  final int channelCount;
  final int filteredEntryCount;
  final int groupCount;
  final List<String> sampleChannels;
  final String? epgURLCandidate;
  final bool epgWasExplicit;

  static IPTVPlaylistImportPreview? fromPayload(Map<dynamic, dynamic> payload) {
    final requestID = payload['requestId'] as String?;
    final sourceName = payload['name'] as String?;
    final channelCount = (payload['channelCount'] as num?)?.toInt();
    if (requestID == null || sourceName == null || channelCount == null) {
      return null;
    }
    final rawSamples = payload['sampleChannels'];
    return IPTVPlaylistImportPreview(
      requestID: requestID,
      sourceName: sourceName,
      originalEntryCount:
          (payload['originalEntryCount'] as num?)?.toInt() ?? channelCount,
      channelCount: channelCount,
      filteredEntryCount: (payload['filteredEntryCount'] as num?)?.toInt() ?? 0,
      groupCount: (payload['groupCount'] as num?)?.toInt() ?? 0,
      sampleChannels: rawSamples is List
          ? rawSamples.map((e) => e.toString()).toList(growable: false)
          : const [],
      epgURLCandidate: payload['epgURLCandidate'] as String?,
      epgWasExplicit: payload['epgWasExplicit'] as bool? ?? false,
    );
  }
}
