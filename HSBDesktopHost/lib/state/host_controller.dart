import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import '../bridge/desktop_native_bridge.dart';
import '../models/desktop_models.dart';
import '../security/tls_identity_manager.dart';
import '../server/desktop_host_server.dart';
import '../storage/host_storage.dart';

class HostController extends ChangeNotifier {
  final DesktopNativeBridge nativeBridge = DesktopNativeBridge();
  final HostStorage storage = HostStorage();

  TlsIdentityBundle? _tlsIdentity;
  DesktopHostServer? _server;

  bool isInitialized = false;
  bool isServerRunning = false;
  String? startupError;

  String osName = Platform.isMacOS ? 'macos' : (Platform.isWindows ? 'windows' : 'desktop');
  String archName = 'arm64';
  String hostName = Platform.localHostname;
  List<String> localIPs = [];
  String pairingPin = HostStorage.generateSixDigitPin();

  SystemPermissionStatus systemPermissions = const SystemPermissionStatus();
  Map<String, dynamic> latestTelemetry = const {};
  final List<AuditLogEntry> auditLogs = [];

  Timer? _statusRefreshTimer;

  HostController() {
    nativeBridge.onTrayAction = _handleTrayAction;
  }

  String get primaryIP => localIPs.isNotEmpty ? localIPs.first : '127.0.0.1';
  int get controlPort => _server?.controlPort ?? 56890;
  int get streamPort => _server?.streamPort ?? 56891;
  String get certFingerprint => _tlsIdentity?.certSha256Hex ?? '';

  DesktopPermissionsConfig get permissions => storage.permissions;
  List<TrustedMobileDevice> get trustedDevices => storage.trustedDevices;
  List<ConnectedClientInfo> get connectedClients => _server?.connectedClients ?? const [];
  bool get isAnyClientMonitoring => _server?.isAnyClientMonitoring ?? false;

  /// 二维码统一格式 (兼容 iOS HSBQRCodeScannerViewController):
  /// hsbremote://desktop?host=...&port=...&streamPort=...&name=...&os=...&id=...&pin=...&fp=...
  String get pairingQrUri {
    final uri = Uri(
      scheme: 'hsbremote',
      host: 'desktop',
      queryParameters: {
        'host': primaryIP,
        'port': '$controlPort',
        'streamPort': '$streamPort',
        'name': hostName,
        'os': osName,
        'id': storage.hostId,
        'pin': pairingPin,
        'fp': certFingerprint,
      },
    );
    return uri.toString();
  }

  Future<void> initialize() async {
    try {
      await storage.init();

      final info = await nativeBridge.getPlatformInfo();
      osName = info['os'] as String? ?? osName;
      archName = info['arch'] as String? ?? archName;
      final nativeName = (info['hostName'] as String? ?? '').trim();
      if (nativeName.isNotEmpty) {
        hostName = nativeName;
      }

      localIPs = await _discoverLocalIPv4Addresses();
      systemPermissions = await nativeBridge.checkPermissions();

      _tlsIdentity = await TlsIdentityManager.loadOrCreate(
        storageDir: storage.dataDir,
        commonName: 'com.never88gone.thlbrowserios',
      );

      _server = DesktopHostServer(
        storage: storage,
        nativeBridge: nativeBridge,
        osName: osName,
        archName: archName,
        hostName: hostName,
        pinProvider: () => pairingPin,
        onDevicePaired: (device) async {
          storage.trustedDevices.removeWhere((d) => d.clientId == device.clientId);
          storage.trustedDevices.insert(0, device);
          await storage.save();
          // 成功配对后立即轮换下一次 6 位动态配对码，防止重放
          pairingPin = HostStorage.generateSixDigitPin();
          notifyListeners();
        },
        onAuditLog: addAuditLog,
        onConnectionsChanged: _syncTrayAndNotify,
      );

      await _server!.start(_tlsIdentity!);
      isServerRunning = true;

      await nativeBridge.startBonjour(
        name: hostName,
        port: controlPort,
        txt: {
          'ver': '1.1',
          'os': osName,
          'arch': archName,
          'hostId': storage.hostId,
          'name': hostName,
          'port': '$controlPort',
          'streamPort': '$streamPort',
          'fp': certFingerprint.length >= 16 ? certFingerprint.substring(0, 16) : certFingerprint,
        },
      );

      latestTelemetry = await nativeBridge.getTelemetry();
      isInitialized = true;
      await _syncTray();

      _statusRefreshTimer?.cancel();
      _statusRefreshTimer = Timer.periodic(const Duration(seconds: 2), (_) => refreshSystemState());
      notifyListeners();
    } catch (e) {
      startupError = e.toString();
      isInitialized = true;
      addAuditLog('error', '初始化失败: $e', isWarning: true);
      notifyListeners();
    }
  }

  Future<void> refreshSystemState() async {
    try {
      final perms = await nativeBridge.checkPermissions();
      final telemetry = await nativeBridge.getTelemetry();
      final ips = await _discoverLocalIPv4Addresses();
      systemPermissions = perms;
      latestTelemetry = telemetry;
      if (ips.isNotEmpty) {
        localIPs = ips;
      }
      await _syncTray();
      notifyListeners();
    } catch (_) {}
  }

  void refreshPin() {
    pairingPin = HostStorage.generateSixDigitPin();
    addAuditLog('pair', '已手动刷新 6 位动态配对码');
    notifyListeners();
  }

  Future<void> updatePermissions(DesktopPermissionsConfig next) async {
    if (next.autoLaunch != storage.permissions.autoLaunch) {
      await nativeBridge.setAutoLaunch(next.autoLaunch);
    }
    storage.permissions = next;
    await storage.save();
    _server?.broadcastPermissions();
    addAuditLog(
      'security',
      '安全策略已更新 (隐私暂停=${next.privacyPaused}, 监控=${next.allowMonitor}, 直点=${next.allowMonitorTouch}, 高危电源=${next.allowPowerDangerous})',
    );
    await _syncTray();
    notifyListeners();
  }

  Future<void> revokeTrustedDevice(String clientId) async {
    final target = storage.trustedDevices.where((d) => d.clientId == clientId).firstOrNull;
    storage.trustedDevices.removeWhere((d) => d.clientId == clientId);
    await storage.save();
    await _server?.revokeClient(clientId);
    addAuditLog('security', '已移除信任设备: ${target?.deviceName ?? clientId}', isWarning: true);
    notifyListeners();
  }

  void addAuditLog(String category, String message, {bool isWarning = false}) {
    auditLogs.insert(
      0,
      AuditLogEntry(
        timestamp: DateTime.now(),
        category: category,
        message: message,
        isWarning: isWarning,
      ),
    );
    if (auditLogs.length > 80) {
      auditLogs.removeRange(80, auditLogs.length);
    }
    notifyListeners();
  }

  void _syncTrayAndNotify() {
    _syncTray();
    notifyListeners();
  }

  Future<void> _syncTray() async {
    try {
      await nativeBridge.updateTrayStatus(
        connectedCount: connectedClients.length,
        monitoring: isAnyClientMonitoring,
        privacyPaused: permissions.privacyPaused,
        hostName: hostName,
        ip: primaryIP,
      );
    } catch (_) {}
  }

  Future<void> _handleTrayAction(String action) async {
    switch (action) {
      case 'toggle_privacy':
        await updatePermissions(permissions.copyWith(privacyPaused: !permissions.privacyPaused));
        break;
      case 'show_window':
        await nativeBridge.showMainWindow();
        break;
      case 'quit':
        await disposeHost();
        exit(0);
    }
  }

  Future<List<String>> _discoverLocalIPv4Addresses() async {
    final list = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') || ip.startsWith('10.') || ip.startsWith('172.')) {
            if (!list.contains(ip)) list.insert(0, ip);
          } else if (!ip.startsWith('198.18.') && !ip.startsWith('127.')) {
            if (!list.contains(ip)) list.add(ip);
          }
        }
      }
    } catch (_) {}
    return list;
  }

  Future<void> disposeHost() async {
    _statusRefreshTimer?.cancel();
    await nativeBridge.stopBonjour();
    await _server?.stop();
  }
}
