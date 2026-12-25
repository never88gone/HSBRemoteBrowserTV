import 'package:flutter/foundation.dart';

import '../../../domain/models/connection_state.dart';
import '../../../domain/models/remote_constants.dart';

sealed class HSBConnectionEvent {
  const HSBConnectionEvent();
}

class StartScanningEvent extends HSBConnectionEvent {
  const StartScanningEvent();
}

class StopScanningEvent extends HSBConnectionEvent {
  const StopScanningEvent();
}

class RequestConnectEvent extends HSBConnectionEvent {
  const RequestConnectEvent({required this.deviceName, required this.mode});
  final String deviceName;
  final HSBRemoteMode mode;
}

class RequestDisconnectEvent extends HSBConnectionEvent {
  const RequestDisconnectEvent([this.reason = 'user']);
  final String reason;
}

class SocketConnectedEvent extends HSBConnectionEvent {
  const SocketConnectedEvent({required this.deviceName, required this.mode});
  final String deviceName;
  final HSBRemoteMode mode;
}

class PairingRequiredEvent extends HSBConnectionEvent {
  const PairingRequiredEvent({this.pinNeeded = true});
  final bool pinNeeded;
}

class PairingSucceededEvent extends HSBConnectionEvent {
  const PairingSucceededEvent();
}

class HandshakeFailedEvent extends HSBConnectionEvent {
  const HandshakeFailedEvent(this.error);
  final String error;
}

class ConnectionLostEvent extends HSBConnectionEvent {
  const ConnectionLostEvent(this.error);
  final String error;
}

class ConnectionTimeoutEvent extends HSBConnectionEvent {
  const ConnectionTimeoutEvent();
}

class PairingTimeoutEvent extends HSBConnectionEvent {
  const PairingTimeoutEvent();
}

class RetryRequestedEvent extends HSBConnectionEvent {
  const RetryRequestedEvent();
}

/// 统一连接状态机（移植自 `HSBConnectionStateMachine.swift`）
class HSBConnectionStateMachine extends ChangeNotifier {
  HSBConnectionStateMachine({
    HSBConnectionState initialState = const HSBConnectionState.disconnected(),
  }) : _currentState = initialState;

  HSBConnectionState _currentState;
  HSBConnectionState get currentState => _currentState;

  HSBRemoteMode _pendingModeBeforePairing = HSBRemoteMode.nativeOnly;
  String? _lastRequestedDeviceName;

  final List<String> _auditHistory = [];
  static const int _maxHistory = 50;

  List<String> get auditHistory => List.unmodifiable(_auditHistory);

  void handle(HSBConnectionEvent event) {
    final current = _currentState;

    switch (current.category) {
      case HSBConnectionCategory.disconnected:
        if (event is StartScanningEvent) {
          _transition(const HSBConnectionState.scanning());
        } else if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.ready(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is PairingRequiredEvent) {
          _transition(
            HSBConnectionState.pairing(
              deviceName: _lastRequestedDeviceName ?? 'Device',
              pinNeeded: event.pinNeeded,
            ),
          );
        }
      case HSBConnectionCategory.scanning:
        if (event is StopScanningEvent) {
          _transition(const HSBConnectionState.disconnected());
        } else if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.ready(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is HandshakeFailedEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is ConnectionLostEvent) {
          _transition(HSBConnectionState.failed(event.error));
        }
      case HSBConnectionCategory.connecting:
        if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          final name = event.deviceName.isEmpty
              ? current.deviceName
              : event.deviceName;
          final mode =
              (event.mode == HSBRemoteMode.nativeOnly &&
                  current.mode == HSBRemoteMode.dual)
              ? current.mode
              : event.mode;
          _transition(HSBConnectionState.ready(deviceName: name, mode: mode));
        } else if (event is PairingRequiredEvent) {
          _pendingModeBeforePairing = current.mode;
          _transition(
            HSBConnectionState.pairing(
              deviceName: current.deviceName,
              pinNeeded: event.pinNeeded,
            ),
          );
        } else if (event is HandshakeFailedEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is ConnectionLostEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is ConnectionTimeoutEvent) {
          _transition(const HSBConnectionState.failed('Connection timed out'));
        } else if (event is RequestDisconnectEvent) {
          _transition(const HSBConnectionState.disconnected());
        }
      case HSBConnectionCategory.pairing:
        if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          final name = event.deviceName.isEmpty
              ? current.deviceName
              : event.deviceName;
          _transition(
            HSBConnectionState.ready(deviceName: name, mode: event.mode),
          );
        } else if (event is PairingSucceededEvent) {
          _transition(
            HSBConnectionState.ready(
              deviceName: current.deviceName,
              mode: _pendingModeBeforePairing,
            ),
          );
        } else if (event is HandshakeFailedEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is ConnectionLostEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is PairingTimeoutEvent) {
          _transition(const HSBConnectionState.failed('Pairing timed out'));
        } else if (event is RequestDisconnectEvent) {
          _transition(const HSBConnectionState.disconnected());
        }
      case HSBConnectionCategory.ready:
        if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          final name = event.deviceName.isEmpty
              ? current.deviceName
              : event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.ready(deviceName: name, mode: event.mode),
          );
        } else if (event is PairingRequiredEvent) {
          _pendingModeBeforePairing = current.mode;
          _transition(
            HSBConnectionState.pairing(
              deviceName: current.deviceName,
              pinNeeded: event.pinNeeded,
            ),
          );
        } else if (event is RequestDisconnectEvent) {
          _transition(const HSBConnectionState.disconnected());
        } else if (event is ConnectionLostEvent) {
          _transition(HSBConnectionState.failed(event.error));
        } else if (event is HandshakeFailedEvent) {
          _transition(HSBConnectionState.failed(event.error));
        }
      case HSBConnectionCategory.failed:
        if (event is RetryRequestedEvent || event is StartScanningEvent) {
          _transition(const HSBConnectionState.scanning());
        } else if (event is RequestConnectEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.connecting(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is SocketConnectedEvent) {
          _lastRequestedDeviceName = event.deviceName;
          _pendingModeBeforePairing = event.mode;
          _transition(
            HSBConnectionState.ready(
              deviceName: event.deviceName,
              mode: event.mode,
            ),
          );
        } else if (event is RequestDisconnectEvent) {
          _transition(const HSBConnectionState.disconnected());
        }
    }
  }

  void _transition(HSBConnectionState target) {
    final old = _currentState;
    if (!_isValidTransition(old.category, target.category)) return;
    _currentState = target;
    _auditHistory.add('[${DateTime.now().toIso8601String()}] $old -> $target');
    if (_auditHistory.length > _maxHistory) {
      _auditHistory.removeAt(0);
    }
    notifyListeners();
  }

  bool _isValidTransition(
    HSBConnectionCategory from,
    HSBConnectionCategory to,
  ) {
    if (from == to) return true;
    return switch (from) {
      HSBConnectionCategory.disconnected =>
        to == HSBConnectionCategory.scanning ||
            to == HSBConnectionCategory.connecting ||
            to == HSBConnectionCategory.pairing ||
            to == HSBConnectionCategory.ready,
      HSBConnectionCategory.scanning =>
        to == HSBConnectionCategory.disconnected ||
            to == HSBConnectionCategory.connecting ||
            to == HSBConnectionCategory.ready ||
            to == HSBConnectionCategory.failed,
      HSBConnectionCategory.connecting =>
        to == HSBConnectionCategory.disconnected ||
            to == HSBConnectionCategory.pairing ||
            to == HSBConnectionCategory.ready ||
            to == HSBConnectionCategory.failed,
      HSBConnectionCategory.pairing =>
        to == HSBConnectionCategory.disconnected ||
            to == HSBConnectionCategory.connecting ||
            to == HSBConnectionCategory.ready ||
            to == HSBConnectionCategory.failed,
      HSBConnectionCategory.ready =>
        to == HSBConnectionCategory.disconnected ||
            to == HSBConnectionCategory.connecting ||
            to == HSBConnectionCategory.pairing ||
            to == HSBConnectionCategory.failed,
      HSBConnectionCategory.failed =>
        to == HSBConnectionCategory.disconnected ||
            to == HSBConnectionCategory.scanning ||
            to == HSBConnectionCategory.connecting ||
            to == HSBConnectionCategory.ready,
    };
  }
}
