/// 桌面宿主 (macOS & Windows) 遥测、权限、显示器与画质档位模型（对齐 `DesktopHostModels.swift`）
class DesktopDisplayInfo {
  const DesktopDisplayInfo({
    required this.id,
    required this.index,
    required this.name,
    required this.width,
    required this.height,
    required this.isMain,
  });

  final int id;
  final int index;
  final String name;
  final int width;
  final int height;
  final bool isMain;

  factory DesktopDisplayInfo.fromMap(Map<dynamic, dynamic> map) {
    final index = (map['index'] as num?)?.toInt() ?? 0;
    return DesktopDisplayInfo(
      id: (map['id'] as num?)?.toInt() ?? 0,
      index: index,
      name: (map['name'] as String?) ?? '显示器 ${index + 1}',
      width: (map['width'] as num?)?.toInt() ?? 1920,
      height: (map['height'] as num?)?.toInt() ?? 1080,
      isMain: (map['isMain'] as bool?) ?? (index == 0),
    );
  }
}

class DesktopQuickApp {
  const DesktopQuickApp({required this.id, required this.name});

  final String id;
  final String name;
}

class DesktopHostPermissions {
  const DesktopHostPermissions({
    this.allowMonitor = true,
    this.allowMonitorTouch = false,
    this.allowPowerDangerous = false,
    this.privacyPaused = false,
  });

  final bool allowMonitor;
  final bool allowMonitorTouch;
  final bool allowPowerDangerous;
  final bool privacyPaused;

  factory DesktopHostPermissions.fromMap(Map<dynamic, dynamic> map) {
    return DesktopHostPermissions(
      allowMonitor: (map['allowMonitor'] as bool?) ?? true,
      allowMonitorTouch: (map['allowMonitorTouch'] as bool?) ?? false,
      allowPowerDangerous: (map['allowPowerDangerous'] as bool?) ?? false,
      privacyPaused: (map['privacyPaused'] as bool?) ?? false,
    );
  }
}

class DesktopHostTelemetry {
  DesktopHostTelemetry({
    this.cpuUsage = 0,
    this.memoryUsedBytes = 0,
    this.memoryTotalBytes = 1,
    this.diskFreeBytes = 0,
    this.diskTotalBytes = 1,
    this.netUpBps = 0,
    this.netDownBps = 0,
    this.batteryPercent = 100,
    this.isCharging = true,
    this.volume = 0.5,
    this.muted = false,
    this.brightness = 0.75,
    this.activeApp = '',
    this.uptimeSec = 0,
    this.displays = const [],
    this.quickApps = const [],
  });

  double cpuUsage;
  double memoryUsedBytes;
  double memoryTotalBytes;
  double diskFreeBytes;
  double diskTotalBytes;
  double netUpBps;
  double netDownBps;
  int batteryPercent;
  bool isCharging;
  double volume;
  bool muted;
  double brightness;
  String activeApp;
  int uptimeSec;
  List<DesktopDisplayInfo> displays;
  List<DesktopQuickApp> quickApps;

  double get memoryRatio {
    if (memoryTotalBytes <= 0) return 0;
    return (memoryUsedBytes / memoryTotalBytes).clamp(0.0, 1.0);
  }

  double get diskUsedRatio {
    if (diskTotalBytes <= 0) return 0;
    return ((diskTotalBytes - diskFreeBytes) / diskTotalBytes).clamp(0.0, 1.0);
  }

  void updateFromMap(Map<dynamic, dynamic> map) {
    if (map['cpuUsage'] is num) cpuUsage = (map['cpuUsage'] as num).toDouble();
    if (map['memoryUsedBytes'] is num) {
      memoryUsedBytes = (map['memoryUsedBytes'] as num).toDouble();
    }
    if (map['memoryTotalBytes'] is num) {
      memoryTotalBytes = (map['memoryTotalBytes'] as num).toDouble();
    }
    if (map['diskFreeBytes'] is num) {
      diskFreeBytes = (map['diskFreeBytes'] as num).toDouble();
    }
    if (map['diskTotalBytes'] is num) {
      diskTotalBytes = (map['diskTotalBytes'] as num).toDouble();
    }
    if (map['netUpBps'] is num) netUpBps = (map['netUpBps'] as num).toDouble();
    if (map['netDownBps'] is num) {
      netDownBps = (map['netDownBps'] as num).toDouble();
    }
    if (map['batteryPercent'] is num) {
      batteryPercent = (map['batteryPercent'] as num).toInt();
    }
    if (map['isCharging'] is bool) isCharging = map['isCharging'] as bool;
    if (map['volume'] is num) volume = (map['volume'] as num).toDouble();
    if (map['muted'] is bool) muted = map['muted'] as bool;
    if (map['brightness'] is num) {
      brightness = (map['brightness'] as num).toDouble();
    }
    if (map['activeApp'] is String) activeApp = map['activeApp'] as String;
    if (map['uptimeSec'] is num) uptimeSec = (map['uptimeSec'] as num).toInt();

    final rawDisplays = map['displays'];
    if (rawDisplays is List) {
      displays = rawDisplays
          .whereType<Map>()
          .map(DesktopDisplayInfo.fromMap)
          .toList(growable: false);
    }

    final rawApps = map['quickApps'];
    if (rawApps is List) {
      quickApps = rawApps
          .whereType<Map>()
          .where((e) => e['id'] is String && e['name'] is String)
          .map(
            (e) => DesktopQuickApp(
              id: e['id'] as String,
              name: e['name'] as String,
            ),
          )
          .toList(growable: false);
    }
  }
}

enum DesktopMonitorQualityPreset {
  eco('省流 480p·5fps', 640, 5, 55),
  balanced('均衡 720p·15fps', 1280, 15, 68),
  hd('高清 1080p·24fps', 1920, 24, 78);

  const DesktopMonitorQualityPreset(
    this.title,
    this.maxWidth,
    this.fps,
    this.quality,
  );
  final String title;
  final int maxWidth;
  final int fps;
  final int quality;
}

class DesktopSyncedLlmConfig {
  const DesktopSyncedLlmConfig({
    this.enabled = false,
    this.providerId = 'deepseek',
    this.endpoint = '',
    this.apiKey = '',
    this.model = '',
    this.avatarName = '小葫芦',
    this.systemPrompt = '你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。',
    this.syncedFromHostName = '',
    this.updatedAt = '',
  });

  final bool enabled;
  final String providerId;
  final String endpoint;
  final String apiKey;
  final String model;
  final String avatarName;
  final String systemPrompt;
  final String syncedFromHostName;
  final String updatedAt;

  bool get isReadyForChat {
    final ep = endpoint.trim();
    final md = model.trim();
    final ak = apiKey.trim();
    return enabled &&
        ep.isNotEmpty &&
        md.isNotEmpty &&
        (ak.isNotEmpty || providerId == 'ollama' || ep.contains('11434'));
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'providerId': providerId,
    'endpoint': endpoint,
    'apiKey': apiKey,
    'model': model,
    'avatarName': avatarName,
    'systemPrompt': systemPrompt,
    'syncedFromHostName': syncedFromHostName,
    'updatedAt': updatedAt,
  };

  factory DesktopSyncedLlmConfig.fromJson(
    Map<dynamic, dynamic> map, {
    String hostName = '',
  }) {
    final prompt = (map['systemPrompt'] as String? ?? '').trim();
    final avatar = (map['avatarName'] as String? ?? '').trim();
    final provider = (map['providerId'] as String? ?? 'deepseek').trim();
    return DesktopSyncedLlmConfig(
      enabled: map['enabled'] as bool? ?? false,
      providerId: provider.isEmpty ? 'custom' : provider,
      endpoint: (map['endpoint'] as String? ?? '').trim(),
      apiKey: (map['apiKey'] as String? ?? '').trim(),
      model: (map['model'] as String? ?? '').trim(),
      avatarName: avatar.isEmpty ? '小葫芦' : avatar,
      systemPrompt: prompt.isEmpty
          ? '你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。'
          : prompt,
      syncedFromHostName:
          hostName.isNotEmpty ? hostName : (map['syncedFromHostName'] as String? ?? ''),
      updatedAt: map['updatedAt'] as String? ?? '',
    );
  }
}
