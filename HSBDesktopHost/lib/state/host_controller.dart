import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import '../bridge/desktop_native_bridge.dart';
import '../models/desktop_models.dart';
import '../security/tls_identity_manager.dart';
import '../server/desktop_host_server.dart';
import '../storage/host_storage.dart';

enum HostNavTarget {
  home,
  security,
  aiModel,
  devicesAndLogs,
}

class HostController extends ChangeNotifier {
  final DesktopNativeBridge nativeBridge;
  final HostStorage storage = HostStorage();

  TlsIdentityBundle? _tlsIdentity;
  DesktopHostServer? _server;

  bool isInitialized = false;
  bool isServerRunning = false;
  String? startupError;

  HostNavTarget requestedNavTarget = HostNavTarget.home;
  int navRequestVersion = 0;

  String osName = Platform.isMacOS ? 'macos' : (Platform.isWindows ? 'windows' : 'desktop');
  String archName = 'arm64';
  String hostName = Platform.localHostname;
  String appBundleName = Platform.isMacOS ? '糖葫芦遥控器.app' : '';
  String appBundlePath = '';
  List<String> localIPs = [];
  String? _selectedPrimaryIp;
  String pairingPin = HostStorage.generateSixDigitPin();
  bool requestedScreenRecordingRestartHint = false;

  SystemPermissionStatus systemPermissions = const SystemPermissionStatus();
  Map<String, dynamic> latestTelemetry = const {};
  final List<AuditLogEntry> auditLogs = [];

  Timer? _statusRefreshTimer;

  HostController({DesktopNativeBridge? nativeBridge})
      : nativeBridge = nativeBridge ?? DesktopNativeBridge() {
    this.nativeBridge.onTrayAction = handleTrayAction;
  }

  String get primaryIP {
    final selected = _selectedPrimaryIp;
    if (selected != null && localIPs.contains(selected)) {
      return selected;
    }
    return localIPs.isNotEmpty ? localIPs.first : '127.0.0.1';
  }

  /// 对设备/主机名称做隐私脱敏，避免截图或录屏场景暴露真实名称
  static String maskDeviceName(String raw, {bool enabled = true}) {
    final clean = raw.trim();
    if (!enabled || clean.isEmpty) return clean;
    final runes = clean.runes.toList();
    if (runes.length <= 2) {
      return '${String.fromCharCode(runes.first)}*';
    }
    if (runes.length <= 5) {
      return '${String.fromCharCode(runes.first)}***${String.fromCharCode(runes.last)}';
    }
    final prefix = String.fromCharCodes(runes.take(2));
    final suffix = String.fromCharCodes(runes.skip(runes.length - 2));
    return '$prefix****$suffix';
  }

  String displayDeviceName(String raw) =>
      maskDeviceName(raw, enabled: permissions.maskDeviceNames);
  int get controlPort => _server?.controlPort ?? 56890;
  int get streamPort => _server?.streamPort ?? 56891;
  String get certFingerprint => _tlsIdentity?.certSha256Hex ?? '';

  DesktopPermissionsConfig get permissions => storage.permissions;
  DesktopLlmConfig get llmConfig => storage.llmConfig;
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
      final bName = (info['bundleName'] as String? ?? '').trim();
      if (bName.isNotEmpty) appBundleName = bName;
      final bPath = (info['bundlePath'] as String? ?? '').trim();
      if (bPath.isNotEmpty) appBundlePath = bPath;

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
        hostIpResolver: _resolveMatchingLocalIp,
        onDevicePaired: (device) async {
          storage.trustedDevices.removeWhere((d) => d.clientId == device.clientId);
          storage.trustedDevices.insert(0, device);
          await storage.save();
          // 成功配对后立即轮换下一次 6 位动态配对码，防止重放
          pairingPin = HostStorage.generateSixDigitPin();
          _syncTray();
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
      if (perms.screenRecording) {
        requestedScreenRecordingRestartHint = false;
      }
      await _syncTray();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> requestScreenRecordingWithHint() async {
    requestedScreenRecordingRestartHint = true;
    await nativeBridge.requestScreenRecordingPermission();
    notifyListeners();
  }

  Future<void> restartApplication() async {
    await disposeHost();
    await nativeBridge.restartApp();
  }

  Future<void> selectPrimaryIp(String ip) async {
    if (!localIPs.contains(ip) || _selectedPrimaryIp == ip) return;
    _selectedPrimaryIp = ip;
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
    await _syncTray();
    addAuditLog('network', '已切换广播网卡地址至 $ip');
    notifyListeners();
  }

  void refreshPin() {
    pairingPin = HostStorage.generateSixDigitPin();
    addAuditLog('pair', '已手动刷新 6 位动态配对码');
    _syncTray();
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

  Future<void> saveAndSyncLlmConfig(DesktopLlmConfig next) async {
    final saved = next.copyWith(updatedAt: DateTime.now().toIso8601String());
    storage.llmConfig = saved;
    await storage.save();
    _server?.broadcastLlmConfig();
    final onlineCount = connectedClients.length;
    addAuditLog(
      'ai',
      '已保存大模型配置 (${saved.providerId}/${saved.model}, Key=${saved.maskedApiKey})，${onlineCount > 0 ? "并已加密推送至 $onlineCount 台在线手机" : "待手机连入后自动同步"}',
    );
    notifyListeners();
  }

  Future<(bool ok, String message)> testLlmConnectivity(DesktopLlmConfig cfg) async {
    final raw = cfg.endpoint.trim();
    if (raw.isEmpty) {
      return (false, '请填写 API Endpoint 地址');
    }
    var urlStr = raw;
    if (!urlStr.endsWith('/chat/completions')) {
      urlStr = urlStr.endsWith('/') ? '${urlStr}chat/completions' : '$urlStr/chat/completions';
    }
    final uri = Uri.tryParse(urlStr);
    if (uri == null || !uri.hasScheme) {
      return (false, 'Endpoint URL 格式无效');
    }
    final sw = Stopwatch()..start();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (cfg.apiKey.trim().isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${cfg.apiKey.trim()}');
      }
      req.write(jsonEncode({
        'model': cfg.model.trim(),
        'messages': [
          {'role': 'user', 'content': 'Hi, reply OK'}
        ],
        'max_tokens': 8,
        'stream': false,
      }));
      final resp = await req.close().timeout(const Duration(seconds: 15));
      final body = await resp.transform(utf8.decoder).join();
      sw.stop();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(body);
        final reply = decoded is Map ? (decoded['choices']?[0]?['message']?['content']?.toString() ?? '') : '';
        addAuditLog('ai', '大模型连通测试成功 (${cfg.model}, ${sw.elapsedMilliseconds}ms)');
        return (true, '连通成功 (${sw.elapsedMilliseconds}ms) · 响应: ${reply.trim()}');
      }
      addAuditLog('ai', '大模型连通测试失败 (HTTP ${resp.statusCode})', isWarning: true);
      return (false, 'HTTP ${resp.statusCode}: ${body.length > 120 ? body.substring(0, 120) : body}');
    } catch (e) {
      return (false, '请求异常: $e');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> revokeTrustedDevice(String clientId) async {
    final target = storage.trustedDevices.where((d) => d.clientId == clientId).firstOrNull;
    storage.trustedDevices.removeWhere((d) => d.clientId == clientId);
    await storage.save();
    await _server?.revokeClient(clientId);
    addAuditLog('security', '已移除信任设备: ${target?.deviceName ?? clientId}', isWarning: true);
    notifyListeners();
  }

  Future<void> clearOfflineTrustedDevices() async {
    final onlineIds = connectedClients.map((e) => e.clientId).toSet();
    final before = storage.trustedDevices.length;
    storage.trustedDevices.removeWhere((d) => !onlineIds.contains(d.clientId));
    final removed = before - storage.trustedDevices.length;
    if (removed > 0) {
      await storage.save();
      addAuditLog('security', '已清理 $removed 台离线历史授权设备');
      notifyListeners();
    }
  }

  void clearAuditLogs() {
    auditLogs.clear();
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
      final permMissing = Platform.isMacOS &&
          (!systemPermissions.accessibility || !systemPermissions.screenRecording);
      await nativeBridge.updateTrayStatus(
        connectedCount: connectedClients.length,
        monitoring: isAnyClientMonitoring,
        privacyPaused: permissions.privacyPaused,
        hostName: hostName,
        ip: primaryIP,
        port: controlPort,
        pin: pairingPin,
        permissionsMissing: permMissing,
      );
    } catch (_) {}
  }

  void requestNavigation(HostNavTarget target) {
    requestedNavTarget = target;
    navRequestVersion++;
    notifyListeners();
  }

  Future<void> handleTrayAction(String action) async {
    switch (action) {
      case 'toggle_privacy':
        await updatePermissions(permissions.copyWith(privacyPaused: !permissions.privacyPaused));
        break;
      case 'refresh_pin':
        refreshPin();
        break;
      case 'show_window':
      case 'open_home':
        await nativeBridge.showMainWindow();
        requestNavigation(HostNavTarget.home);
        break;
      case 'open_security':
        await nativeBridge.showMainWindow();
        requestNavigation(HostNavTarget.security);
        break;
      case 'open_ai':
        await nativeBridge.showMainWindow();
        requestNavigation(HostNavTarget.aiModel);
        break;
      case 'open_devices':
        await nativeBridge.showMainWindow();
        requestNavigation(HostNavTarget.devicesAndLogs);
        break;
      case 'quit':
        await disposeHost();
        exit(0);
    }
  }

  String _resolveMatchingLocalIp(String remoteIp) {
    final parts = remoteIp.split('.');
    if (parts.length == 4) {
      final prefix = '${parts[0]}.${parts[1]}.${parts[2]}.';
      for (final ip in localIPs) {
        if (ip.startsWith(prefix)) return ip;
      }
    }
    return primaryIP;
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
        final ifLower = iface.name.toLowerCase();
        final isVirtual = ifLower.startsWith('bridge') || ifLower.startsWith('utun') || ifLower.startsWith('vnic');
        for (final addr in iface.addresses) {
          final ip = addr.address;
          final isVmSubnet = ip.startsWith('192.168.64.') || ip.startsWith('198.18.') || ip.startsWith('127.');
          if ((ip.startsWith('192.168.') || ip.startsWith('10.') || ip.startsWith('172.')) && !isVirtual && !isVmSubnet) {
            if (!list.contains(ip)) list.insert(0, ip);
          } else if (!ip.startsWith('127.') && !ip.startsWith('198.18.')) {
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
