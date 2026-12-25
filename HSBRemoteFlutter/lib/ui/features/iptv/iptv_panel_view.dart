import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../data/repositories/iptv_repository.dart';
import '../../../domain/models/iptv_models.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生 `ModernIPTVControlView.swift` + `ModernIPTVControlBar.swift` + `ModernIPTVChannelDirectoryView.swift`
class IPTVPanelView extends StatefulWidget {
  const IPTVPanelView({super.key, this.isWide = false});

  final bool isWide;

  @override
  State<IPTVPanelView> createState() => _IPTVPanelViewState();
}

class _IPTVPanelViewState extends State<IPTVPanelView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _inputDigits = '';
  Timer? _digitTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final repo = context.read<IPTVRepository>();
        if (repo.screenClient.isConnected) {
          repo.refreshCatalog();
        }
      }
    });
  }

  @override
  void dispose() {
    _digitTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _appendDigit(String d, IPTVRepository repo) {
    if (_inputDigits.length >= 6) return;
    setState(() => _inputDigits += d);
    _digitTimer?.cancel();
    _digitTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted || _inputDigits.isEmpty) return;
      _commitDigits(repo);
    });
  }

  void _backspaceDigit() {
    if (_inputDigits.isEmpty) return;
    _digitTimer?.cancel();
    setState(() {
      _inputDigits = _inputDigits.substring(0, _inputDigits.length - 1);
    });
    if (_inputDigits.isNotEmpty) {
      final repo = context.read<IPTVRepository>();
      _digitTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted || _inputDigits.isEmpty) return;
        _commitDigits(repo);
      });
    }
  }

  void _commitDigits(IPTVRepository repo) {
    _digitTimer?.cancel();
    if (_inputDigits.isEmpty) return;
    final val = _inputDigits;
    setState(() => _inputDigits = '');
    repo.playByNumber(val);
  }

  Future<void> _showImportSourceDialog(IPTVRepository repo) async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final epgCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.iptvImportTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: ctx.l10n.iptvSourceName),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: urlCtrl,
              decoration: InputDecoration(
                labelText: ctx.l10n.iptvM3uUrl,
                hintText: 'https://...',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: epgCtrl,
              decoration: InputDecoration(
                labelText: ctx.l10n.iptvEpgUrl,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuoPalette.accentRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.iptvImportBtn),
          ),
        ],
      ),
    );
    if (ok == true &&
        nameCtrl.text.trim().isNotEmpty &&
        urlCtrl.text.trim().isNotEmpty) {
      repo.importSource(
        name: nameCtrl.text.trim(),
        url: urlCtrl.text.trim(),
        epgUrl: epgCtrl.text.trim(),
      );
    }
  }

  Future<void> _showSourcesSheet(IPTVRepository repo) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1B23),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    ctx.l10n.iptvManageSources,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TactilePressable(
                  onTap: () {
                    Navigator.pop(ctx);
                    _showImportSourceDialog(repo);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: DuoPalette.accentRed.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      ctx.l10n.iptvAddSource,
                      style: const TextStyle(
                        color: DuoPalette.accentRed,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (repo.sources.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  ctx.l10n.iptvNoSources,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 13,
                  ),
                ),
              )
            else
              ...repo.sources.map(
                (s) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  title: Text(
                    s.name,
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    ctx.l10n.iptvChannelCount(s.channelCount),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.48),
                      fontSize: 12,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(CupertinoIcons.refresh, size: 18),
                        onPressed: () => repo.refreshSource(s.name),
                      ),
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.trash,
                          color: DuoPalette.accentRed,
                          size: 18,
                        ),
                        onPressed: () => repo.deleteSource(s.name),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<IPTVRepository>();
    final isConnected = repo.screenClient.isConnected;

    if (widget.isWide) {
      return _buildWideDuo(repo, isConnected);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _nowPlayingCard(repo, isConnected),
        const SizedBox(height: 16),
        _channelVolumeTowers(repo, isConnected),
        const SizedBox(height: 16),
        _actionBar(repo, isConnected),
        const SizedBox(height: 14),
        _sourceManagementButton(repo, isConnected),
        const SizedBox(height: 18),
        _favoritesSection(repo, isConnected),
        const SizedBox(height: 18),
        _channelDirectoryView(repo, isConnected),
        const SizedBox(height: 18),
        _numberPadView(repo, isConnected),
      ],
    );
  }

  Widget _buildWideDuo(IPTVRepository repo, bool isConnected) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              _nowPlayingCard(repo, isConnected),
              const SizedBox(height: 12),
              _channelVolumeTowers(repo, isConnected),
              const SizedBox(height: 12),
              _actionBar(repo, isConnected),
              const SizedBox(height: 14),
              _numberPadView(repo, isConnected),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              _favoritesSection(repo, isConnected),
              const SizedBox(height: 14),
              _channelDirectoryView(repo, isConnected),
              const SizedBox(height: 14),
              _sourceManagementButton(repo, isConnected),
            ],
          ),
        ),
      ],
    );
  }

  /// 1. 正播放态卡片 (`ModernIPTVNowPlayingCard`)
  Widget _nowPlayingCard(IPTVRepository repo, bool isConnected) {
    final l10n = context.l10n;
    final currentName =
        repo.currentChannelTitle ??
        (isConnected ? l10n.iptvSelectChannel : l10n.iptvConnectToBrowse);
    final isFav = repo.currentIsFavorite;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: DuoPalette.accentRed.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              repo.isPlaying ? CupertinoIcons.tv_fill : CupertinoIcons.tv,
              color: DuoPalette.accentRed,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isConnected ? repo.playbackSummary : l10n.iptvTvOffline,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.52),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  currentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          TactilePressable(
            onTap: () {
              if (!isConnected || repo.currentChannelId == null) return;
              repo.toggleCurrentFavorite();
            },
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(
                isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                color: isFav
                    ? const Color(0xFFFF375F)
                    : Colors.white.withValues(alpha: isConnected ? 0.55 : 0.25),
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 2. 频道 CH / 音量 VOL 双塔 (`ModernIPTVChannelVolumeTowers`)
  Widget _channelVolumeTowers(IPTVRepository repo, bool isConnected) {
    return Row(
      children: [
        Expanded(
          child: _controlTower(
            title: context.l10n.iptvTowerChannel,
            upperIcon: CupertinoIcons.chevron_up,
            lowerIcon: CupertinoIcons.chevron_down,
            enabled: isConnected,
            onUpper: repo.channelUp,
            onLower: repo.channelDown,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _controlTower(
            title: context.l10n.iptvTowerVolume,
            upperIcon: CupertinoIcons.speaker_3_fill,
            lowerIcon: CupertinoIcons.speaker_1_fill,
            enabled: isConnected,
            onUpper: repo.volumeUp,
            onLower: repo.volumeDown,
          ),
        ),
      ],
    );
  }

  Widget _controlTower({
    required String title,
    required IconData upperIcon,
    required IconData lowerIcon,
    required bool enabled,
    required VoidCallback onUpper,
    required VoidCallback onLower,
  }) {
    final fg = Colors.white.withValues(alpha: enabled ? 0.92 : 0.35);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.54),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TactilePressable(
            onTap: onUpper,
            child: Container(
              height: 52,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF282A33),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(upperIcon, color: fg, size: 21),
            ),
          ),
          const SizedBox(height: 8),
          TactilePressable(
            onTap: onLower,
            child: Container(
              height: 52,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF282A33),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(lowerIcon, color: fg, size: 21),
            ),
          ),
        ],
      ),
    );
  }

  /// 3. 5 等宽竖向快捷功能栏 (`ModernIPTVActionBar`)
  Widget _actionBar(IPTVRepository repo, bool isConnected) {
    return Row(
      children: [
        Expanded(
          child: _barButton(
            label: context.l10n.iptvMute,
            icon: CupertinoIcons.speaker_slash_fill,
            enabled: isConnected,
            onTap: repo.toggleMute,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _barButton(
            label: repo.wantsPlayback
                ? context.l10n.iptvPause
                : context.l10n.iptvPlay,
            icon: repo.wantsPlayback
                ? CupertinoIcons.pause_fill
                : CupertinoIcons.play_fill,
            enabled: isConnected,
            onTap: repo.togglePlayPause,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _barButton(
            label: context.l10n.iptvEpg,
            icon: CupertinoIcons.list_bullet_below_rectangle,
            enabled: isConnected,
            onTap: repo.openEpg,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _barButton(
            label: context.l10n.iptvList,
            icon: CupertinoIcons.square_stack_3d_up,
            enabled: isConnected,
            onTap: repo.openChannelList,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _barButton(
            label: context.l10n.iptvRefresh,
            icon: CupertinoIcons.refresh,
            enabled: isConnected,
            onTap: repo.triggerIptvRefresh,
          ),
        ),
      ],
    );
  }

  Widget _barButton({
    required String label,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final fg = Colors.white.withValues(alpha: enabled ? 0.90 : 0.35);
    return TactilePressable(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1D24),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.05),
            width: 0.7,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 4. 通栏「管理频道源与节目单」按钮
  Widget _sourceManagementButton(IPTVRepository repo, bool isConnected) {
    return TactilePressable(
      onTap: () {
        if (isConnected) repo.refreshCatalog();
        _showSourcesSheet(repo);
      },
      child: Container(
        width: double.infinity,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1D24),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.tray_arrow_down,
              size: 16,
              color: Colors.white.withValues(alpha: isConnected ? 0.9 : 0.4),
            ),
            const SizedBox(width: 7),
            Text(
              context.l10n.iptvManageSources,
              style: TextStyle(
                color: Colors.white.withValues(alpha: isConnected ? 0.92 : 0.4),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 5. 收藏频道 (`ModernIPTVFavoritesSection`)
  Widget _favoritesSection(IPTVRepository repo, bool isConnected) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(CupertinoIcons.heart_fill, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              context.l10n.iptvFavorites,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (repo.favorites.isEmpty)
          Text(
            context.l10n.iptvFavoritesEmpty,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.48),
              fontSize: 12,
            ),
          )
        else
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: repo.favorites.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final ch = repo.favorites[idx];
                return TactilePressable(
                  onTap: () => repo.playChannel(ch),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1D24),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        ch.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  /// 6. 频道目录 (`ModernIPTVChannelDirectoryView`)
  Widget _channelDirectoryView(IPTVRepository repo, bool isConnected) {
    final list = repo.filteredChannels;
    final total = repo.channels.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.l10n.iptvDirectoryTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (total > 0)
              Text(
                '${list.length} / $total',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.48),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (repo.sources.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1D24),
              borderRadius: BorderRadius.circular(11),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: repo.sources.any((s) => s.name == repo.selectedSource)
                    ? repo.selectedSource
                    : repo.sources.first.name,
                dropdownColor: const Color(0xFF232530),
                items: repo.sources
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.name,
                        child: Row(
                          children: [
                            const Icon(
                              CupertinoIcons.tv,
                              size: 15,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.name,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) repo.setSource(v);
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        // 无边框深灰圆角搜索框（1:1 复刻原生 TextField）
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C1D24),
            borderRadius: BorderRadius.circular(11),
          ),
          child: TextField(
            controller: _searchCtrl,
            enabled: isConnected,
            onChanged: repo.setQuery,
            style: const TextStyle(color: Colors.white, fontSize: 14.5),
            decoration: InputDecoration(
              hintText: context.l10n.iptvSearchHint,
              hintStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.36),
                fontSize: 14.5,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 12,
              ),
            ),
          ),
        ),
        if (repo.groups.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _groupChip(repo, context.l10n.iptvGroupAll, null, '全部'),
                const SizedBox(width: 7),
                ...repo.groups.map(
                  (g) => Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: _groupChip(repo, g.name, g.count, g.name),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (list.isEmpty && !repo.isLoading)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            alignment: Alignment.center,
            child: Column(
              children: [
                Text(
                  repo.catalogError != null
                      ? context.l10n.iptvLoadTimeout
                      : (isConnected
                            ? context.l10n.iptvNoMatching
                            : context.l10n.iptvConnectToLoad),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.48),
                    fontSize: 13.5,
                  ),
                ),
                if (repo.catalogError != null && isConnected) ...[
                  const SizedBox(height: 10),
                  TactilePressable(
                    onTap: repo.refreshCatalog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF282A33),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Text(
                        context.l10n.iptvRetry,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
        else ...[
          for (final ch in list) _channelRow(repo, ch, isConnected),
          if (repo.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(child: CupertinoActivityIndicator(radius: 10)),
            ),
        ],
      ],
    );
  }

  Widget _groupChip(
    IPTVRepository repo,
    String title,
    int? count,
    String groupKey,
  ) {
    final selected = repo.selectedGroup == groupKey;
    return TactilePressable(
      onTap: () => repo.setGroup(groupKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? DuoPalette.accentRed.withValues(alpha: 0.22)
              : const Color(0xFF1C1D24),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Center(
          child: Text(
            count != null ? '$title $count' : title,
            style: TextStyle(
              color: selected ? DuoPalette.accentRed : Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _channelRow(
    IPTVRepository repo,
    IPTVRemoteChannel channel,
    bool isConnected,
  ) {
    final active = channel.id == repo.currentChannelId;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D24),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: isConnected ? () => repo.playChannel(channel) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        channel.number?.toString() ?? '—',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.48),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            channel.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if ((channel.programTitle ?? '').isNotEmpty)
                            Text(
                              channel.programTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.48),
                                fontSize: 11.5,
                              ),
                            )
                          else if (channel.group.isNotEmpty)
                            Text(
                              channel.group,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.48),
                                fontSize: 11.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (active)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          CupertinoIcons.waveform,
                          size: 16,
                          color: DuoPalette.accentRed,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: isConnected ? () => repo.toggleFavorite(channel) : null,
            icon: Icon(
              channel.isFavorite
                  ? CupertinoIcons.heart_fill
                  : CupertinoIcons.heart,
              size: 18,
              color: channel.isFavorite
                  ? const Color(0xFFFF375F)
                  : Colors.white.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }

  /// 7. 嵌入式数字选台九宫格 (`ModernIPTVNumberPadView`)
  Widget _numberPadView(IPTVRepository repo, bool isConnected) {
    final l10n = context.l10n;
    final labels = [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      l10n.keyboardDel,
      '0',
      l10n.commonOk,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              l10n.iptvNumberPad,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              _inputDigits.isEmpty
                  ? l10n.iptvEnterChannelNum
                  : l10n.iptvAutoSwitchHint(_inputDigits),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.50),
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: labels.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 46,
          ),
          itemBuilder: (_, idx) {
            final label = labels[idx];
            final isDel = idx == 9;
            final isOk = idx == 11;
            final enabled = isConnected && (!isOk || _inputDigits.isNotEmpty);
            return TactilePressable(
              onTap: () {
                if (!enabled) return;
                if (isDel) {
                  _backspaceDigit();
                } else if (isOk) {
                  _commitDigits(repo);
                } else {
                  _appendDigit(label, repo);
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1D24),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: enabled ? 0.94 : 0.35),
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
