import 'dart:async';
import 'dart:math';

/// Equal Jitter 指数退避重连策略引擎（移植自 `HSBReconnectionPolicy.swift`）
class HSBReconnectionPolicy {
  HSBReconnectionPolicy({
    this.baseDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
    this.backoffMultiplier = 2.0,
    this.maxRetryAttempts = 5,
    this.stabilityThreshold = const Duration(seconds: 10),
    Random? random,
  }) : _random = random ?? Random();

  final Duration baseDelay;
  final Duration maxDelay;
  final double backoffMultiplier;
  final int maxRetryAttempts;
  final Duration stabilityThreshold;
  final Random _random;

  int _currentRetryCount = 0;
  int get currentRetryCount => _currentRetryCount;

  bool _isManualDisconnect = false;
  bool get isManualDisconnect => _isManualDisconnect;

  Timer? _scheduledTimer;
  Timer? _stabilityTimer;

  void markManualDisconnect() {
    _isManualDisconnect = true;
    cancelAllTimers();
    _currentRetryCount = 0;
  }

  void notifyConnected({VoidCallback? onStable}) {
    _isManualDisconnect = false;
    _scheduledTimer?.cancel();
    _scheduledTimer = null;

    _stabilityTimer?.cancel();
    _stabilityTimer = Timer(stabilityThreshold, () {
      _currentRetryCount = 0;
      _stabilityTimer = null;
      onStable?.call();
    });
  }

  bool scheduleReconnectIfEligible(
    void Function(int attempt, Duration delay) action,
  ) {
    if (_isManualDisconnect) return false;
    _stabilityTimer?.cancel();
    _stabilityTimer = null;

    if (_currentRetryCount >= maxRetryAttempts) {
      return false;
    }

    final delay = computeEqualJitterDelay(_currentRetryCount);
    _currentRetryCount += 1;
    final attempt = _currentRetryCount;

    _scheduledTimer?.cancel();
    _scheduledTimer = Timer(delay, () {
      _scheduledTimer = null;
      action(attempt, delay);
    });
    return true;
  }

  void immediateRetryOnNetworkRestored(VoidCallback action) {
    if (_isManualDisconnect) return;
    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    scheduleMicrotask(action);
  }

  void cancelAllTimers() {
    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    _stabilityTimer?.cancel();
    _stabilityTimer = null;
  }

  Duration computeEqualJitterDelay(int attempt) {
    final baseMs = baseDelay.inMilliseconds.toDouble();
    final maxMs = maxDelay.inMilliseconds.toDouble();
    final expMs = baseMs * pow(backoffMultiplier, attempt).toDouble();
    final capMs = min(maxMs, expMs);
    final half = capMs / 2.0;
    final jitter = _random.nextDouble() * half;
    return Duration(milliseconds: (half + jitter).round());
  }

  void dispose() {
    cancelAllTimers();
  }
}

typedef VoidCallback = void Function();
