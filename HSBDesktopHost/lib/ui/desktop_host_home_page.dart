import 'dart:io';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/desktop_models.dart';
import '../state/host_controller.dart';
import '../theme/duo_theme.dart';

class DesktopHostHomePage extends StatefulWidget {
  final HostController controller;

  const DesktopHostHomePage({super.key, required this.controller});

  @override
  State<DesktopHostHomePage> createState() => _DesktopHostHomePageState();
}

enum _HostSection {
  overview('总览配对', Icons.qr_code_2_rounded),
  aiModel('AI 大模型', Icons.auto_awesome_rounded),
  security('安全权限', Icons.verified_user_rounded),
  devicesAndLogs('设备日志', Icons.devices_other_rounded);

  final String label;
  final IconData icon;
  const _HostSection(this.label, this.icon);
}

class _DesktopHostHomePageState extends State<DesktopHostHomePage> {
  _HostSection _activeSection = _HostSection.overview;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        return Scaffold(
          backgroundColor: DuoTheme.canvasBg,
          body: SafeArea(
            child: Column(
              children: [
                _buildTopHeader(ctrl),
                if (ctrl.isAnyClientMonitoring) _buildActiveMonitorBanner(ctrl),
                if (ctrl.startupError != null) _buildErrorBanner(ctrl.startupError!),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final showSidebar = constraints.maxWidth >= 740;
                      if (showSidebar) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildSidebarNav(ctrl),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                                child: _buildSectionBody(ctrl, constraints.maxWidth - 172),
                              ),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          _buildCompactTabStrip(ctrl),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                              child: _buildSectionBody(ctrl, constraints.maxWidth),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSidebarNav(HostController ctrl) {
    final perm = ctrl.systemPermissions;
    final hasPermAlert = Platform.isMacOS && (!perm.accessibility || !perm.screenRecording);
    final onlineCount = ctrl.connectedClients.length;

    return Container(
      width: 172,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      decoration: const BoxDecoration(
        color: DuoTheme.canvasBg,
        border: Border(right: BorderSide(color: DuoTheme.stroke)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final sec in _HostSection.values) ...[
            _NavRailItem(
              section: sec,
              selected: _activeSection == sec,
              badgeText: sec == _HostSection.devicesAndLogs && onlineCount > 0 ? '$onlineCount' : null,
              hasAlertDot: (sec == _HostSection.security && hasPermAlert) ||
                  (sec == _HostSection.aiModel && ctrl.llmConfig.enabled && ctrl.llmConfig.isConfigured),
              alertDotColor: sec == _HostSection.security ? DuoTheme.warmOrange : DuoTheme.readyGreen,
              onTap: () => setState(() => _activeSection = sec),
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: DuoTheme.cardFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DuoTheme.stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ctrl.llmConfig.enabled && ctrl.llmConfig.isConfigured ? 'AI 同步已就绪' : 'AI 同步未配置',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: ctrl.llmConfig.enabled && ctrl.llmConfig.isConfigured
                        ? DuoTheme.readyGreen
                        : DuoTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '已配对 ${ctrl.trustedDevices.length} 台手机',
                  style: const TextStyle(fontSize: 10.5, color: DuoTheme.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactTabStrip(HostController ctrl) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: DuoTheme.canvasBg,
        border: Border(bottom: BorderSide(color: DuoTheme.stroke)),
      ),
      child: Row(
        children: _HostSection.values.map((sec) {
          final selected = _activeSection == sec;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _activeSection = sec),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? DuoTheme.hawthornRed : DuoTheme.cardElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: selected ? DuoTheme.accentRed : DuoTheme.stroke),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(sec.icon, size: 14, color: selected ? Colors.white : DuoTheme.textSecondary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          sec.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? Colors.white : DuoTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionBody(HostController ctrl, double contentWidth) {
    final isWide = contentWidth >= 700;
    switch (_activeSection) {
      case _HostSection.overview:
        return Column(
          children: [
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildPairingCard(ctrl)),
                  const SizedBox(width: 18),
                  Expanded(child: _buildTelemetryCard(ctrl)),
                ],
              )
            else ...[
              _buildPairingCard(ctrl),
              const SizedBox(height: 16),
              _buildTelemetryCard(ctrl),
            ],
            const SizedBox(height: 16),
            _buildOverviewQuickLinksRow(ctrl),
          ],
        );

      case _HostSection.aiModel:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                _LlmSyncConfigCard(controller: ctrl),
                const SizedBox(height: 14),
                _buildAiSyncTipCard(ctrl),
              ],
            ),
          ),
        );

      case _HostSection.security:
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildPermissionHealthCard(ctrl)),
              const SizedBox(width: 18),
              Expanded(child: _buildSecuritySwitchCard(ctrl)),
            ],
          );
        }
        return Column(
          children: [
            _buildPermissionHealthCard(ctrl),
            const SizedBox(height: 16),
            _buildSecuritySwitchCard(ctrl),
          ],
        );

      case _HostSection.devicesAndLogs:
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildTrustedDevicesCard(ctrl)),
              const SizedBox(width: 18),
              Expanded(child: _buildAuditLogCard(ctrl)),
            ],
          );
        }
        return Column(
          children: [
            _buildTrustedDevicesCard(ctrl),
            const SizedBox(height: 16),
            _buildAuditLogCard(ctrl),
          ],
        );
    }
  }

  Widget _buildOverviewQuickLinksRow(HostController ctrl) {
    final perm = ctrl.systemPermissions;
    final permOk = !Platform.isMacOS || (perm.accessibility && perm.screenRecording);
    final llmReady = ctrl.llmConfig.enabled && ctrl.llmConfig.isConfigured;

    return Row(
      children: [
        Expanded(
          child: _QuickJumpTile(
            icon: Icons.auto_awesome_rounded,
            tint: llmReady ? DuoTheme.readyGreen : DuoTheme.brandBlue,
            title: 'AI 大模型同步',
            subtitle: llmReady ? '${ctrl.llmConfig.model} · 已开启' : '前往配置 API Key',
            onTap: () => setState(() => _activeSection = _HostSection.aiModel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickJumpTile(
            icon: Icons.verified_user_rounded,
            tint: permOk ? DuoTheme.readyGreen : DuoTheme.warmOrange,
            title: '权限与安全策略',
            subtitle: permOk ? '系统权限均已就绪' : '待授予辅助/录屏权限',
            onTap: () => setState(() => _activeSection = _HostSection.security),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickJumpTile(
            icon: Icons.devices_other_rounded,
            tint: DuoTheme.textPrimary,
            title: '设备与审计日志',
            subtitle: '${ctrl.connectedClients.length} 在线 / ${ctrl.trustedDevices.length} 已配对',
            onTap: () => setState(() => _activeSection = _HostSection.devicesAndLogs),
          ),
        ),
      ],
    );
  }

  Widget _buildAiSyncTipCard(HostController ctrl) {
    return DuoCard(
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: DuoTheme.brandBlue.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.tips_and_updates_rounded, color: DuoTheme.brandBlue, size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              '保存后配置会经由 TLS 加密通道自动同步给已配对 iPhone；若使用本机 Ollama (localhost)，下发时将自动转换为当前局域网 IP。',
              style: TextStyle(fontSize: 12, color: DuoTheme.textSecondary, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(HostController ctrl) {
    final perms = ctrl.permissions;
    final onlineCount = ctrl.connectedClients.length;
    final statusColor = !ctrl.isServerRunning
        ? DuoTheme.accentRed
        : (perms.privacyPaused ? DuoTheme.warmOrange : DuoTheme.readyGreen);

    final statusLabel = !ctrl.isServerRunning
        ? '服务未启动'
        : (perms.privacyPaused
            ? '隐私暂停中'
            : (onlineCount > 0 ? '已连接 $onlineCount 台手机' : '局域网广播待命中'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: DuoTheme.canvasBg,
        border: Border(bottom: BorderSide(color: DuoTheme.stroke)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.asset('assets/app_icon.png', width: 40, height: 40),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        '糖葫芦遥控器',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: DuoTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: DuoTheme.hawthornRed.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: DuoTheme.hawthornRed.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        Platform.isMacOS ? 'macOS 宿主 v1.0.5' : 'Windows 宿主 v1.0.5',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: DuoTheme.accentRed,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${ctrl.hostName}  ·  ${ctrl.primaryIP}:${ctrl.controlPort}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: DuoTheme.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: DuoTheme.cardElevated,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: statusColor.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  statusLabel,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _HeaderButton(
            icon: perms.privacyPaused ? Icons.lock_reset_rounded : Icons.pause_circle_outline_rounded,
            label: perms.privacyPaused ? '恢复遥控' : '隐私暂停',
            tint: perms.privacyPaused ? DuoTheme.readyGreen : DuoTheme.warmOrange,
            onPressed: () {
              ctrl.updatePermissions(perms.copyWith(privacyPaused: !perms.privacyPaused));
            },
          ),
          const SizedBox(width: 6),
          _HeaderButton(
            icon: Icons.minimize_rounded,
            label: '最小化到托盘',
            tint: DuoTheme.textSecondary,
            onPressed: () => ctrl.nativeBridge.hideToTray(),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveMonitorBanner(HostController ctrl) {
    final viewers = ctrl.connectedClients.where((c) => c.isMonitoring).map((c) => c.deviceName).join('、');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      color: DuoTheme.accentRed.withValues(alpha: 0.16),
      child: Row(
        children: [
          const Icon(Icons.visibility_rounded, size: 17, color: DuoTheme.accentRed),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '屏幕实时监控中：设备「$viewers」正在查看您的电脑桌面画面',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: DuoTheme.textPrimary),
            ),
          ),
          TextButton(
            onPressed: () {
              ctrl.updatePermissions(ctrl.permissions.copyWith(privacyPaused: true));
            },
            child: const Text('一键暂停画面', style: TextStyle(color: DuoTheme.accentRed, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      color: DuoTheme.accentRed.withValues(alpha: 0.25),
      child: Text('启动异常：$error', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
    );
  }

  // 旧版单页堆叠列已拆分为左侧导航 + 4 个独立子页面 (_buildSectionBody)

  Widget _buildPairingCard(HostController ctrl) {
    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.qr_code_2_rounded, color: DuoTheme.accentRed, size: 20),
              const SizedBox(width: 8),
              const Text(
                '手机端扫码 / 配对码连接',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: ctrl.refreshPin,
                icon: const Icon(Icons.refresh_rounded, size: 16, color: DuoTheme.brandBlue),
                label: const Text('刷新 PIN', style: TextStyle(fontSize: 12, color: DuoTheme.brandBlue)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: ctrl.pairingQrUri,
                  version: QrVersions.auto,
                  size: 132,
                  gapless: false,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '6 位动态安全配对码',
                      style: TextStyle(fontSize: 12, color: DuoTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: DuoTheme.cardElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DuoTheme.strokeBright),
                      ),
                      child: Text(
                        ctrl.pairingPin.split('').join(' '),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3,
                          color: DuoTheme.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '打开 iPhone「糖葫芦遥控器」，点击设备列表中的「${ctrl.hostName}」输入配对码，或点击右上角扫码图标扫一扫直接免密连接。',
                      style: const TextStyle(fontSize: 11.5, color: DuoTheme.textSecondary, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionHealthCard(HostController ctrl) {
    final perm = ctrl.systemPermissions;
    final isMac = Platform.isMacOS;
    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_rounded, color: DuoTheme.brandBlue, size: 20),
              const SizedBox(width: 8),
              const Text(
                '系统权限体检中心',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
              const Spacer(),
              IconButton(
                onPressed: ctrl.refreshSystemState,
                icon: const Icon(Icons.sync_rounded, size: 18, color: DuoTheme.textSecondary),
                tooltip: '重新检测',
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (isMac) ...[
            _PermissionRow(
              title: '辅助功能权限（鼠标与键盘控制必需）',
              granted: perm.accessibility,
              actionLabel: '前往授权',
              onAction: () => ctrl.nativeBridge.requestAccessibilityPermission(),
            ),
            const SizedBox(height: 10),
            _PermissionRow(
              title: '屏幕录制权限（实时桌面监控必需）',
              granted: perm.screenRecording,
              actionLabel: '前往授权',
              onAction: () => ctrl.nativeBridge.requestScreenRecordingPermission(),
            ),
          ] else ...[
            _PermissionRow(
              title: 'Windows 本地网络入站监听通道',
              granted: perm.firewallAllowed,
              actionLabel: '检查防火墙',
              onAction: () => ctrl.nativeBridge.openFirewallSettings(),
            ),
            const SizedBox(height: 10),
            const _PermissionRow(
              title: '系统原生鼠键注入 & DXGI/GDI 抓屏',
              granted: true,
              actionLabel: '',
              onAction: null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSecuritySwitchCard(HostController ctrl) {
    final p = ctrl.permissions;
    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_rounded, color: DuoTheme.warmOrange, size: 20),
              SizedBox(width: 8),
              Text(
                '安全边界与运行策略',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SwitchItem(
            title: '允许手机端查看屏幕监控画面',
            subtitle: '关闭后任何手机都无法拉取桌面图像流',
            value: p.allowMonitor,
            onChanged: (v) => ctrl.updatePermissions(p.copyWith(allowMonitor: v)),
          ),
          _SwitchItem(
            title: '允许在监控画面上直接点击操作（默认关）',
            subtitle: '开启后可在手机看屏画面上直接轻触点击桌面元素',
            value: p.allowMonitorTouch,
            onChanged: (v) => ctrl.updatePermissions(p.copyWith(allowMonitorTouch: v)),
          ),
          _SwitchItem(
            title: '允许远程执行睡眠 / 重启 / 关机（默认关）',
            subtitle: '安全起见，锁屏与熄屏始终可用；关机等高危动作需显式放行',
            value: p.allowPowerDangerous,
            onChanged: (v) => ctrl.updatePermissions(p.copyWith(allowPowerDangerous: v)),
          ),
          _SwitchItem(
            title: '开机自动启动并常驻托盘',
            subtitle: '登录电脑后自动后台待命，随时可手机唤醒控制',
            value: p.autoLaunch,
            onChanged: (v) => ctrl.updatePermissions(p.copyWith(autoLaunch: v)),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryCard(HostController ctrl) {
    final t = ctrl.latestTelemetry;
    final cpu = (t['cpuUsage'] as num?)?.toDouble() ?? 0.0;
    final memUsed = (t['memoryUsedBytes'] as num?)?.toDouble() ?? 0.0;
    final memTotal = (t['memoryTotalBytes'] as num?)?.toDouble() ?? 1.0;
    final memPct = memTotal > 0 ? (memUsed / memTotal * 100.0).clamp(0.0, 100.0) : 0.0;
    final vol = ((t['volume'] as num?)?.toDouble() ?? 0.0) * 100.0;
    final activeApp = (t['activeApp'] as String? ?? '').trim();
    final displays = (t['displays'] as List?)?.length ?? 1;

    String formatGBNum(double bytes) => (bytes / (1024 * 1024 * 1024)).toStringAsFixed(1);

    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.speed_rounded, color: DuoTheme.readyGreen, size: 20),
              const SizedBox(width: 8),
              const Text(
                '本机真实运行遥测',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
              const Spacer(),
              Text(
                '$displays 块显示器',
                style: const TextStyle(fontSize: 12, color: DuoTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _MetricTile(label: 'CPU 负载', value: '${cpu.toStringAsFixed(1)}%', accent: DuoTheme.brandBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: _MetricTile(
                  label: '内存占用 (${memPct.toStringAsFixed(0)}%)',
                  value: '${formatGBNum(memUsed)} / ${formatGBNum(memTotal)} GB',
                  accent: DuoTheme.warmOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: _MetricTile(label: '系统主音量', value: '${vol.toStringAsFixed(0)}%', accent: DuoTheme.readyGreen),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: DuoTheme.cardElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.window_rounded, size: 15, color: DuoTheme.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '当前前台窗口：${activeApp.isEmpty ? "桌面 / 系统" : activeApp}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: DuoTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustedDevicesCard(HostController ctrl) {
    final devices = ctrl.trustedDevices;
    final onlineIds = ctrl.connectedClients.map((e) => e.clientId).toSet();

    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.devices_rounded, color: DuoTheme.accentRed, size: 20),
              const SizedBox(width: 8),
              Text(
                '已授权移动设备 (${devices.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (devices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  '暂无已配对手机，请用 iPhone 端扫码或输入上方 6 位配对码完成绑定',
                  style: TextStyle(fontSize: 12, color: DuoTheme.textMuted),
                ),
              ),
            )
          else
            Column(
              children: devices.map((dev) {
                final isOnline = onlineIds.contains(dev.clientId);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: DuoTheme.cardElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isOnline ? DuoTheme.readyGreen.withValues(alpha: 0.4) : DuoTheme.stroke,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.phone_iphone_rounded,
                        size: 20,
                        color: isOnline ? DuoTheme.readyGreen : DuoTheme.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dev.deviceName,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: DuoTheme.textPrimary),
                            ),
                            Text(
                              isOnline ? '当前在线可控' : '已离线 · 最近连接 ${_formatTime(dev.lastSeenAt)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isOnline ? DuoTheme.readyGreen : DuoTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => ctrl.revokeTrustedDevice(dev.clientId),
                        child: const Text('移除授权', style: TextStyle(fontSize: 12, color: DuoTheme.accentRed)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildAuditLogCard(HostController ctrl) {
    final logs = ctrl.auditLogs;
    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, color: DuoTheme.textSecondary, size: 20),
              SizedBox(width: 8),
              Text(
                '连接与指令审计日志',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 280,
            child: logs.isEmpty
                ? const Center(child: Text('暂无日志记录', style: TextStyle(fontSize: 12, color: DuoTheme.textMuted)))
                : ListView.builder(
                    itemCount: logs.length,
                    itemBuilder: (context, idx) {
                      final log = logs[idx];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3.5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTime(log.timestamp),
                              style: const TextStyle(
                                fontSize: 11,
                                color: DuoTheme.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                log.message,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: log.isWarning ? DuoTheme.warmOrange : DuoTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color tint;
  final VoidCallback onPressed;

  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.tint,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: tint,
        side: BorderSide(color: tint.withValues(alpha: 0.35)),
        backgroundColor: DuoTheme.cardElevated,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String title;
  final bool granted;
  final String actionLabel;
  final VoidCallback? onAction;

  const _PermissionRow({
    required this.title,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: DuoTheme.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: granted ? DuoTheme.readyGreen.withValues(alpha: 0.35) : DuoTheme.warmOrange.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Icon(
            granted ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 18,
            color: granted ? DuoTheme.readyGreen : DuoTheme.warmOrange,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: DuoTheme.textPrimary),
            ),
          ),
          if (granted)
            const Text('已就绪', style: TextStyle(fontSize: 12, color: DuoTheme.readyGreen, fontWeight: FontWeight.w600))
          else if (onAction != null && actionLabel.isNotEmpty)
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: DuoTheme.warmOrange,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(actionLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}

class _SwitchItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchItem({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DuoTheme.textPrimary)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: DuoTheme.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: DuoTheme.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DuoTheme.stroke),
      ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, style: const TextStyle(fontSize: 11, color: DuoTheme.textSecondary), maxLines: 1),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _LlmPreset {
  final String id;
  final String label;
  final String endpoint;
  final String defaultModel;

  const _LlmPreset(this.id, this.label, this.endpoint, this.defaultModel);
}

const _llmPresets = [
  _LlmPreset('deepseek', 'DeepSeek', 'https://api.deepseek.com/v1', 'deepseek-chat'),
  _LlmPreset('openai', 'OpenAI', 'https://api.openai.com/v1', 'gpt-4o-mini'),
  _LlmPreset('qwen', '通义千问', 'https://dashscope.aliyuncs.com/compatible-mode/v1', 'qwen-plus'),
  _LlmPreset('moonshot', 'Kimi', 'https://api.moonshot.cn/v1', 'moonshot-v1-8k'),
  _LlmPreset('ollama', 'Ollama 本地', 'http://localhost:11434/v1', 'qwen2.5:7b'),
  _LlmPreset('custom', '自定义', '', ''),
];

class _LlmSyncConfigCard extends StatefulWidget {
  final HostController controller;

  const _LlmSyncConfigCard({required this.controller});

  @override
  State<_LlmSyncConfigCard> createState() => _LlmSyncConfigCardState();
}

class _LlmSyncConfigCardState extends State<_LlmSyncConfigCard> {
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _avatarNameCtrl;
  late final TextEditingController _promptCtrl;

  bool _enabled = false;
  String _providerId = 'deepseek';
  bool _obscureKey = true;
  bool _showPersonaFields = false;
  bool _isTesting = false;
  bool? _lastTestOk;
  String _statusNotice = '';
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _endpointCtrl = TextEditingController();
    _apiKeyCtrl = TextEditingController();
    _modelCtrl = TextEditingController();
    _avatarNameCtrl = TextEditingController();
    _promptCtrl = TextEditingController();
    _hydrateFromController();
    widget.controller.addListener(_onControllerUpdated);
  }

  void _onControllerUpdated() {
    if (!_hydrated && widget.controller.isInitialized) {
      setState(_hydrateFromController);
    }
  }

  void _hydrateFromController() {
    final cfg = widget.controller.llmConfig;
    _enabled = cfg.enabled;
    _providerId = cfg.providerId;
    _endpointCtrl.text = cfg.endpoint;
    _apiKeyCtrl.text = cfg.apiKey;
    _modelCtrl.text = cfg.model;
    _avatarNameCtrl.text = cfg.avatarName;
    _promptCtrl.text = cfg.systemPrompt;
    if (widget.controller.isInitialized) {
      _hydrated = true;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    _endpointCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _avatarNameCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  DesktopLlmConfig _buildCurrentConfig({bool? overrideEnabled}) {
    return DesktopLlmConfig(
      enabled: overrideEnabled ?? _enabled,
      providerId: _providerId,
      endpoint: _endpointCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      model: _modelCtrl.text.trim(),
      avatarName: _avatarNameCtrl.text.trim().isEmpty ? '小葫芦' : _avatarNameCtrl.text.trim(),
      systemPrompt: _promptCtrl.text.trim(),
    );
  }

  Future<void> _onTestPressed() async {
    setState(() {
      _isTesting = true;
      _lastTestOk = null;
      _statusNotice = '正在测试 API 连通性...';
    });
    final (ok, msg) = await widget.controller.testLlmConnectivity(_buildCurrentConfig());
    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _lastTestOk = ok;
      _statusNotice = msg;
    });
  }

  Future<void> _onSaveAndSyncPressed() async {
    final cfg = _buildCurrentConfig(overrideEnabled: true);
    if (cfg.endpoint.isEmpty || cfg.model.isEmpty) {
      setState(() {
        _lastTestOk = false;
        _statusNotice = '请先填写 API Endpoint 与模型名称';
      });
      return;
    }
    setState(() => _enabled = true);
    await widget.controller.saveAndSyncLlmConfig(cfg);
    if (!mounted) return;
    final online = widget.controller.connectedClients.length;
    setState(() {
      _lastTestOk = true;
      _statusNotice = online > 0
          ? '已保存并通过 TLS 同步到 $online 台在线手机'
          : '已加密保存，手机连入后将自动同步用于人物实时对话';
    });
  }

  @override
  Widget build(BuildContext context) {
    final online = widget.controller.connectedClients.length;
    return DuoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: DuoTheme.brandBlue, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '大模型 API 配置 · 手机人物实时对话同步',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: DuoTheme.textPrimary),
                ),
              ),
              Switch(
                value: _enabled,
                onChanged: (v) async {
                  setState(() => _enabled = v);
                  await widget.controller.saveAndSyncLlmConfig(_buildCurrentConfig(overrideEnabled: v));
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            '在此填写兼容 OpenAI 格式的大模型 API Key，保存后自动安全同步给已连接手机，驱动手机端人物头像实时语音/文字对话。',
            style: TextStyle(fontSize: 11.5, color: DuoTheme.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _llmPresets.map((preset) {
              final selected = _providerId == preset.id;
              return ChoiceChip(
                label: Text(preset.label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: selected ? Colors.white : DuoTheme.textSecondary)),
                selected: selected,
                selectedColor: DuoTheme.accentRed,
                backgroundColor: DuoTheme.cardElevated,
                side: BorderSide(color: selected ? DuoTheme.accentRed : DuoTheme.stroke),
                onSelected: (_) {
                  setState(() {
                    _providerId = preset.id;
                    if (preset.endpoint.isNotEmpty) {
                      _endpointCtrl.text = preset.endpoint;
                    }
                    if (preset.defaultModel.isNotEmpty) {
                      _modelCtrl.text = preset.defaultModel;
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          _buildInputField(
            controller: _endpointCtrl,
            label: 'API Base URL (OpenAI 兼容)',
            hint: 'https://api.deepseek.com/v1',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _buildInputField(
                  controller: _apiKeyCtrl,
                  label: 'API Key',
                  hint: 'sk-xxxxxxxxxxxxxxxx',
                  obscure: _obscureKey,
                  suffix: IconButton(
                    icon: Icon(_obscureKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 17, color: DuoTheme.textSecondary),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    tooltip: _obscureKey ? '显示 Key' : '隐藏 Key',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _buildInputField(
                  controller: _modelCtrl,
                  label: '模型名称 (Model)',
                  hint: 'deepseek-chat',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => setState(() => _showPersonaFields = !_showPersonaFields),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_showPersonaFields ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: DuoTheme.brandBlue),
                  const SizedBox(width: 4),
                  const Text('手机端数字人物昵称与人设提示词', style: TextStyle(fontSize: 12, color: DuoTheme.brandBlue, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          if (_showPersonaFields) ...[
            const SizedBox(height: 8),
            _buildInputField(
              controller: _avatarNameCtrl,
              label: '人物头像昵称',
              hint: '小葫芦',
            ),
            const SizedBox(height: 8),
            _buildInputField(
              controller: _promptCtrl,
              label: '角色系统提示词 (System Prompt)',
              hint: '输入人物性格与对话风格...',
              maxLines: 2,
            ),
          ],
          if (_statusNotice.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: (_lastTestOk == true ? DuoTheme.readyGreen : (_lastTestOk == false ? DuoTheme.accentRed : DuoTheme.brandBlue)).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _statusNotice,
                style: TextStyle(
                  fontSize: 11.5,
                  color: _lastTestOk == true ? DuoTheme.readyGreen : (_lastTestOk == false ? DuoTheme.accentRed : DuoTheme.textPrimary),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _isTesting ? null : _onTestPressed,
                icon: _isTesting
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.network_check_rounded, size: 16),
                label: Text(_isTesting ? '测试中...' : '测试连通性', style: const TextStyle(fontSize: 12.5)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DuoTheme.textPrimary,
                  side: const BorderSide(color: DuoTheme.strokeBright),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _onSaveAndSyncPressed,
                  icon: const Icon(Icons.send_to_mobile_rounded, size: 16),
                  label: Text(
                    online > 0 ? '保存并同步至手机 ($online)' : '保存并启用自动同步',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DuoTheme.accentRed,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool obscure = false,
    int maxLines = 1,
    Widget? suffix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: DuoTheme.textSecondary, fontWeight: FontWeight.w500)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          obscureText: obscure,
          maxLines: obscure ? 1 : maxLines,
          style: const TextStyle(fontSize: 12.5, color: DuoTheme.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 12, color: DuoTheme.textMuted.withValues(alpha: 0.7)),
            isDense: true,
            filled: true,
            fillColor: DuoTheme.cardElevated,
            suffixIcon: suffix,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: DuoTheme.stroke),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: DuoTheme.brandBlue),
            ),
          ),
        ),
      ],
    );
  }
}

class _NavRailItem extends StatelessWidget {
  final _HostSection section;
  final bool selected;
  final String? badgeText;
  final bool hasAlertDot;
  final Color alertDotColor;
  final VoidCallback onTap;

  const _NavRailItem({
    required this.section,
    required this.selected,
    this.badgeText,
    this.hasAlertDot = false,
    this.alertDotColor = DuoTheme.warmOrange,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? DuoTheme.hawthornRed : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? DuoTheme.accentRed : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                section.icon,
                size: 17,
                color: selected ? Colors.white : DuoTheme.textSecondary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  section.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : DuoTheme.textSecondary,
                  ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white.withValues(alpha: 0.22) : DuoTheme.cardElevated,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText!,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                )
              else if (hasAlertDot)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: alertDotColor, shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickJumpTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickJumpTile({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: DuoCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: tint, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: DuoTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: DuoTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: DuoTheme.textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
