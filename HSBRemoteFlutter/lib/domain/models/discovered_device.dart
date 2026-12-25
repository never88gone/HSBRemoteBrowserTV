import 'remote_constants.dart';

enum HSBDeviceKind {
  appleTV,
  androidTV,
  browserTV,
  macAirPlay,
  desktopHost,
}

class DiscoveredDevice {
  const DiscoveredDevice({
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    required this.modelName,
    required this.kind,
    this.serviceType = '',
    this.streamPort = HSBRemoteConstants.desktopDefaultStreamPort,
    this.osName = '',
    this.hostId = '',
    this.txtRecords = const {},
  });

  final String id;
  final String name;
  final String host;
  final int port;
  final String modelName;
  final HSBDeviceKind kind;
  final String serviceType;
  final int streamPort;
  final String osName;
  final String hostId;
  final Map<String, String> txtRecords;

  bool get isNativeAppleTV => kind == HSBDeviceKind.appleTV;
  bool get isNativeAndroidTV => kind == HSBDeviceKind.androidTV;
  bool get isBrowserApp => kind == HSBDeviceKind.browserTV;
  bool get isMacDevice => kind == HSBDeviceKind.macAirPlay;
  bool get isDesktopHost => kind == HSBDeviceKind.desktopHost;

  String get displayTypeLabel {
    switch (kind) {
      case HSBDeviceKind.appleTV:
        return 'Apple TV 原生';
      case HSBDeviceKind.androidTV:
        return 'Android TV 原生';
      case HSBDeviceKind.browserTV:
        return '糖葫芦大屏浏览器';
      case HSBDeviceKind.macAirPlay:
        return 'Mac 隔空播放';
      case HSBDeviceKind.desktopHost:
        return osName.toLowerCase().contains('win') ? 'Windows 桌面宿主' : 'macOS 桌面宿主';
    }
  }

  DiscoveredDevice copyWith({
    String? id,
    String? name,
    String? host,
    int? port,
    String? modelName,
    HSBDeviceKind? kind,
    String? serviceType,
    int? streamPort,
    String? osName,
    String? hostId,
    Map<String, String>? txtRecords,
  }) {
    return DiscoveredDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      modelName: modelName ?? this.modelName,
      kind: kind ?? this.kind,
      serviceType: serviceType ?? this.serviceType,
      streamPort: streamPort ?? this.streamPort,
      osName: osName ?? this.osName,
      hostId: hostId ?? this.hostId,
      txtRecords: txtRecords ?? this.txtRecords,
    );
  }

  factory DiscoveredDevice.fromPlatformMap(Map<dynamic, dynamic> raw) {
    final serviceType = (raw['serviceType'] ?? '').toString();
    final name = (raw['name'] ?? '').toString().trim();
    final host = (raw['host'] ?? '').toString().trim();
    final port = (raw['port'] as num?)?.toInt() ?? 0;
    final txt = <String, String>{};
    final rawTxt = raw['txt'];
    if (rawTxt is Map) {
      rawTxt.forEach((k, v) {
        txt[k.toString()] = v?.toString() ?? '';
      });
    }

    final model = txt['model'] ?? txt['am'] ?? '';
    final osName = txt['os'] ?? '';
    final hostId = txt['hostId'] ?? txt['id'] ?? '';
    final streamPort =
        int.tryParse(txt['streamPort'] ?? '') ??
        HSBRemoteConstants.desktopDefaultStreamPort;

    final HSBDeviceKind kind;
    if (serviceType.contains('thltv')) {
      kind = HSBDeviceKind.browserTV;
    } else if (serviceType.contains('hsbdesktop')) {
      kind = HSBDeviceKind.desktopHost;
    } else if (serviceType.contains('androidtvremote2')) {
      kind = HSBDeviceKind.androidTV;
    } else if (_looksLikeMac(name: name, model: model)) {
      kind = HSBDeviceKind.macAirPlay;
    } else {
      kind = HSBDeviceKind.appleTV;
    }

    final resolvedPort = port > 0
        ? port
        : switch (kind) {
            HSBDeviceKind.browserTV => HSBRemoteConstants.screenDefaultPort,
            HSBDeviceKind.desktopHost =>
              HSBRemoteConstants.desktopDefaultControlPort,
            HSBDeviceKind.androidTV => HSBRemoteConstants.androidTVDefaultPort,
            HSBDeviceKind.macAirPlay => HSBRemoteConstants.airPlayDefaultPort,
            HSBDeviceKind.appleTV => HSBRemoteConstants.companionDefaultPort,
          };

    final id = hostId.isNotEmpty
        ? '${kind.name}:$hostId'
        : '${kind.name}:${host.isNotEmpty ? host : name}:$resolvedPort';

    return DiscoveredDevice(
      id: id,
      name: name.isNotEmpty ? name : host,
      host: host,
      port: resolvedPort,
      modelName: model.isNotEmpty ? model : kind.name,
      kind: kind,
      serviceType: serviceType,
      streamPort: streamPort,
      osName: osName,
      hostId: hostId,
      txtRecords: txt,
    );
  }

  static bool _looksLikeMac({required String name, required String model}) {
    final lowerName = name.toLowerCase();
    final lowerModel = model.toLowerCase();
    return lowerModel.startsWith('mac') ||
        lowerName.contains('macbook') ||
        lowerName.contains('mac mini') ||
        lowerName.contains('mac studio') ||
        lowerName.contains('imac') ||
        lowerName.contains('mac pro');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is DiscoveredDevice && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
