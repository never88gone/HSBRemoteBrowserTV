class DesktopPermissionsConfig {
  final bool allowMonitor;
  final bool allowMonitorTouch;
  final bool allowPowerDangerous;
  final bool privacyPaused;
  final bool autoLaunch;
  final bool maskDeviceNames;

  const DesktopPermissionsConfig({
    this.allowMonitor = true,
    this.allowMonitorTouch = false,
    this.allowPowerDangerous = false,
    this.privacyPaused = false,
    this.autoLaunch = false,
    this.maskDeviceNames = true,
  });

  DesktopPermissionsConfig copyWith({
    bool? allowMonitor,
    bool? allowMonitorTouch,
    bool? allowPowerDangerous,
    bool? privacyPaused,
    bool? autoLaunch,
    bool? maskDeviceNames,
  }) {
    return DesktopPermissionsConfig(
      allowMonitor: allowMonitor ?? this.allowMonitor,
      allowMonitorTouch: allowMonitorTouch ?? this.allowMonitorTouch,
      allowPowerDangerous: allowPowerDangerous ?? this.allowPowerDangerous,
      privacyPaused: privacyPaused ?? this.privacyPaused,
      autoLaunch: autoLaunch ?? this.autoLaunch,
      maskDeviceNames: maskDeviceNames ?? this.maskDeviceNames,
    );
  }

  Map<String, dynamic> toJson() => {
        'allowMonitor': allowMonitor,
        'allowMonitorTouch': allowMonitorTouch,
        'allowPowerDangerous': allowPowerDangerous,
        'privacyPaused': privacyPaused,
        'autoLaunch': autoLaunch,
        'maskDeviceNames': maskDeviceNames,
      };

  factory DesktopPermissionsConfig.fromJson(Map<String, dynamic> json) {
    return DesktopPermissionsConfig(
      allowMonitor: json['allowMonitor'] as bool? ?? true,
      allowMonitorTouch: json['allowMonitorTouch'] as bool? ?? false,
      allowPowerDangerous: json['allowPowerDangerous'] as bool? ?? false,
      privacyPaused: json['privacyPaused'] as bool? ?? false,
      autoLaunch: json['autoLaunch'] as bool? ?? false,
      maskDeviceNames: json['maskDeviceNames'] as bool? ?? true,
    );
  }
}

class TrustedMobileDevice {
  final String clientId;
  final String deviceName;
  final String tokenHash;
  final DateTime pairedAt;
  final DateTime lastSeenAt;

  const TrustedMobileDevice({
    required this.clientId,
    required this.deviceName,
    required this.tokenHash,
    required this.pairedAt,
    required this.lastSeenAt,
  });

  TrustedMobileDevice copyWith({
    String? deviceName,
    DateTime? lastSeenAt,
  }) {
    return TrustedMobileDevice(
      clientId: clientId,
      deviceName: deviceName ?? this.deviceName,
      tokenHash: tokenHash,
      pairedAt: pairedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'clientId': clientId,
        'deviceName': deviceName,
        'tokenHash': tokenHash,
        'pairedAt': pairedAt.toIso8601String(),
        'lastSeenAt': lastSeenAt.toIso8601String(),
      };

  factory TrustedMobileDevice.fromJson(Map<String, dynamic> json) {
    return TrustedMobileDevice(
      clientId: json['clientId'] as String? ?? '',
      deviceName: json['deviceName'] as String? ?? 'iPhone',
      tokenHash: json['tokenHash'] as String? ?? '',
      pairedAt: DateTime.tryParse(json['pairedAt'] as String? ?? '') ?? DateTime.now(),
      lastSeenAt: DateTime.tryParse(json['lastSeenAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class SystemPermissionStatus {
  final bool accessibility;
  final bool screenRecording;
  final bool firewallAllowed;

  const SystemPermissionStatus({
    this.accessibility = false,
    this.screenRecording = false,
    this.firewallAllowed = true,
  });

  factory SystemPermissionStatus.fromMap(Map<dynamic, dynamic> map) {
    return SystemPermissionStatus(
      accessibility: map['accessibility'] as bool? ?? false,
      screenRecording: map['screenRecording'] as bool? ?? false,
      firewallAllowed: map['firewallAllowed'] as bool? ?? true,
    );
  }
}

class ConnectedClientInfo {
  final String clientId;
  final String deviceName;
  final String remoteAddress;
  final bool isMonitoring;
  final DateTime connectedAt;

  const ConnectedClientInfo({
    required this.clientId,
    required this.deviceName,
    required this.remoteAddress,
    required this.isMonitoring,
    required this.connectedAt,
  });
}

class AuditLogEntry {
  final DateTime timestamp;
  final String category;
  final String message;
  final bool isWarning;

  const AuditLogEntry({
    required this.timestamp,
    required this.category,
    required this.message,
    this.isWarning = false,
  });
}

class MonitorSubscription {
  int displayId;
  int maxWidth;
  int fps;
  int quality;

  MonitorSubscription({
    this.displayId = 0,
    this.maxWidth = 1280,
    this.fps = 15,
    this.quality = 65,
  });
}

class DesktopLlmConfig {
  final bool enabled;
  final String providerId;
  final String endpoint;
  final String apiKey;
  final String model;
  final String avatarName;
  final String systemPrompt;
  final String updatedAt;

  const DesktopLlmConfig({
    this.enabled = false,
    this.providerId = 'deepseek',
    this.endpoint = 'https://api.deepseek.com/v1',
    this.apiKey = '',
    this.model = 'deepseek-chat',
    this.avatarName = '小葫芦',
    this.systemPrompt = '你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。',
    this.updatedAt = '',
  });

  bool get isConfigured =>
      endpoint.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      (apiKey.trim().isNotEmpty || providerId == 'ollama' || endpoint.contains('11434'));

  String get maskedApiKey {
    final k = apiKey.trim();
    if (k.isEmpty) return '(未填写)';
    if (k.length <= 8) return '****';
    return '${k.substring(0, 4)}****${k.substring(k.length - 4)}';
  }

  DesktopLlmConfig copyWith({
    bool? enabled,
    String? providerId,
    String? endpoint,
    String? apiKey,
    String? model,
    String? avatarName,
    String? systemPrompt,
    String? updatedAt,
  }) {
    return DesktopLlmConfig(
      enabled: enabled ?? this.enabled,
      providerId: providerId ?? this.providerId,
      endpoint: endpoint ?? this.endpoint,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      avatarName: avatarName ?? this.avatarName,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'providerId': providerId,
        'endpoint': endpoint,
        'apiKey': apiKey,
        'model': model,
        'avatarName': avatarName,
        'systemPrompt': systemPrompt,
        'updatedAt': updatedAt,
      };

  /// 当向手机端下发配置时，自动将 localhost / 127.0.0.1 改写为手机所连接的电脑局域网真实 IP
  Map<String, dynamic> toSyncJsonForRemote(String? localHostIp) {
    var syncedEndpoint = endpoint.trim();
    if (localHostIp != null && localHostIp.isNotEmpty && !localHostIp.startsWith('127.')) {
      final parsed = Uri.tryParse(syncedEndpoint);
      if (parsed != null && (parsed.host == 'localhost' || parsed.host == '127.0.0.1' || parsed.host == '::1')) {
        syncedEndpoint = parsed.replace(host: localHostIp).toString();
      }
    }
    return {
      'enabled': enabled,
      'providerId': providerId,
      'endpoint': syncedEndpoint,
      'apiKey': apiKey.trim(),
      'model': model.trim(),
      'avatarName': avatarName.trim().isEmpty ? '小葫芦' : avatarName.trim(),
      'systemPrompt': systemPrompt.trim(),
      'updatedAt': updatedAt,
    };
  }

  factory DesktopLlmConfig.fromJson(Map<String, dynamic> json) {
    return DesktopLlmConfig(
      enabled: json['enabled'] as bool? ?? false,
      providerId: json['providerId'] as String? ?? 'deepseek',
      endpoint: json['endpoint'] as String? ?? 'https://api.deepseek.com/v1',
      apiKey: json['apiKey'] as String? ?? '',
      model: json['model'] as String? ?? 'deepseek-chat',
      avatarName: json['avatarName'] as String? ?? '小葫芦',
      systemPrompt: json['systemPrompt'] as String? ??
          '你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。',
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}
