class DesktopPermissionsConfig {
  final bool allowMonitor;
  final bool allowMonitorTouch;
  final bool allowPowerDangerous;
  final bool privacyPaused;
  final bool autoLaunch;

  const DesktopPermissionsConfig({
    this.allowMonitor = true,
    this.allowMonitorTouch = false,
    this.allowPowerDangerous = false,
    this.privacyPaused = false,
    this.autoLaunch = false,
  });

  DesktopPermissionsConfig copyWith({
    bool? allowMonitor,
    bool? allowMonitorTouch,
    bool? allowPowerDangerous,
    bool? privacyPaused,
    bool? autoLaunch,
  }) {
    return DesktopPermissionsConfig(
      allowMonitor: allowMonitor ?? this.allowMonitor,
      allowMonitorTouch: allowMonitorTouch ?? this.allowMonitorTouch,
      allowPowerDangerous: allowPowerDangerous ?? this.allowPowerDangerous,
      privacyPaused: privacyPaused ?? this.privacyPaused,
      autoLaunch: autoLaunch ?? this.autoLaunch,
    );
  }

  Map<String, dynamic> toJson() => {
        'allowMonitor': allowMonitor,
        'allowMonitorTouch': allowMonitorTouch,
        'allowPowerDangerous': allowPowerDangerous,
        'privacyPaused': privacyPaused,
        'autoLaunch': autoLaunch,
      };

  factory DesktopPermissionsConfig.fromJson(Map<String, dynamic> json) {
    return DesktopPermissionsConfig(
      allowMonitor: json['allowMonitor'] as bool? ?? true,
      allowMonitorTouch: json['allowMonitorTouch'] as bool? ?? false,
      allowPowerDangerous: json['allowPowerDangerous'] as bool? ?? false,
      privacyPaused: json['privacyPaused'] as bool? ?? false,
      autoLaunch: json['autoLaunch'] as bool? ?? false,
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
