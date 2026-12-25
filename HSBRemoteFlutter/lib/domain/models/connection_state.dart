import 'remote_constants.dart';

enum HSBConnectionCategory {
  disconnected,
  scanning,
  connecting,
  pairing,
  ready,
  failed,
}

class HSBConnectionState {
  const HSBConnectionState._({
    required this.category,
    this.deviceName = '',
    this.mode = HSBRemoteMode.dual,
    this.pinNeeded = false,
    this.error = '',
  });

  const HSBConnectionState.disconnected()
    : this._(category: HSBConnectionCategory.disconnected);

  const HSBConnectionState.scanning()
    : this._(category: HSBConnectionCategory.scanning);

  const HSBConnectionState.connecting({
    required String deviceName,
    required HSBRemoteMode mode,
  }) : this._(
         category: HSBConnectionCategory.connecting,
         deviceName: deviceName,
         mode: mode,
       );

  const HSBConnectionState.pairing({
    required String deviceName,
    required bool pinNeeded,
  }) : this._(
         category: HSBConnectionCategory.pairing,
         deviceName: deviceName,
         pinNeeded: pinNeeded,
       );

  const HSBConnectionState.ready({
    required String deviceName,
    required HSBRemoteMode mode,
  }) : this._(
         category: HSBConnectionCategory.ready,
         deviceName: deviceName,
         mode: mode,
       );

  const HSBConnectionState.failed(String error)
    : this._(category: HSBConnectionCategory.failed, error: error);

  final HSBConnectionCategory category;
  final String deviceName;
  final HSBRemoteMode mode;
  final bool pinNeeded;
  final String error;

  bool get isReady => category == HSBConnectionCategory.ready;
  bool get isConnecting => category == HSBConnectionCategory.connecting;
  bool get isPairing => category == HSBConnectionCategory.pairing;
  bool get isFailed => category == HSBConnectionCategory.failed;

  @override
  String toString() => switch (category) {
    HSBConnectionCategory.disconnected => 'disconnected',
    HSBConnectionCategory.scanning => 'scanning',
    HSBConnectionCategory.connecting =>
      'connecting(device: $deviceName, mode: ${mode.identifier})',
    HSBConnectionCategory.pairing =>
      'pairing(device: $deviceName, pinNeeded: $pinNeeded)',
    HSBConnectionCategory.ready =>
      'ready(device: $deviceName, mode: ${mode.identifier})',
    HSBConnectionCategory.failed => 'failed(error: $error)',
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HSBConnectionState &&
          other.category == category &&
          other.deviceName == deviceName &&
          other.mode == mode &&
          other.pinNeeded == pinNeeded &&
          other.error == error);

  @override
  int get hashCode =>
      Object.hash(category, deviceName, mode, pinNeeded, error);
}
