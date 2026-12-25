import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../../../data/protocols/screen/screen_commands.dart';
import '../../../domain/models/remote_constants.dart';
import '../../core/duo_theme.dart';

class _StrokeRecord {
  _StrokeRecord({
    required this.points,
    required this.color,
    required this.width,
  });

  final List<Offset> points; // 归一化坐标 0..1
  final Color color;
  final double width;
}

/// 1:1 复刻原生 `ModernPDFControlView.swift`
/// - 窄屏：120px 商务翻页双子大键 + 4 等宽快捷导航（首页/撤销/清空/尾页）+ 激光笔色盘与实时画板
/// - 宽屏：跨中轴 16:9 画板 + 左下翻页/导航 + 右下色盘/线宽/激光切换/演讲计时器
class PDFPanelView extends StatefulWidget {
  const PDFPanelView({super.key, this.isWide = false});

  final bool isWide;

  @override
  State<PDFPanelView> createState() => _PDFPanelViewState();
}

class _PDFPanelViewState extends State<PDFPanelView> {
  String _selectedColorKey = HSBDrawConstants.colorRed;
  double _selectedWidth = 4.0;
  bool _isLaserMode = true;
  bool _hasSentBegan = false;

  final List<_StrokeRecord> _completedStrokes = [];
  List<Offset> _currentStrokeNorm = [];
  Offset? _livePointerNorm;

  int _elapsedSeconds = 0;
  bool _isTimerRunning = false;
  Timer? _timer;

  static const _palette = <(String key, Color color)>[
    (HSBDrawConstants.colorRed, Color(0xFFFF3B30)),
    (HSBDrawConstants.colorBlue, DuoPalette.brandBlue),
    (HSBDrawConstants.colorYellow, Color(0xFFFFD60A)),
    (HSBDrawConstants.colorGreen, Color(0xFF34C759)),
    (HSBDrawConstants.colorWhite, Colors.white),
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isTimerRunning && mounted) {
        setState(() => _elapsedSeconds += 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Color get _activeColor => _palette
      .firstWhere((e) => e.$1 == _selectedColorKey, orElse: () => _palette[0])
      .$2;

  String get _formattedTime {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _sendDraw(String type, {Offset? norm}) {
    final coordinator = context.read<DualModeRemoteCoordinator>();
    coordinator.screenClient.send(
      HSBScreenCommand.pdfDraw(
        type: type,
        x: norm?.dx,
        y: norm?.dy,
        color: _selectedColorKey,
        width: _selectedWidth,
        isLaser: _isLaserMode,
      ),
    );
  }

  void _undo() {
    setState(() {
      if (_completedStrokes.isNotEmpty) _completedStrokes.removeLast();
    });
    _sendDraw(HSBDrawConstants.typeUndo);
  }

  void _clear() {
    setState(() {
      _completedStrokes.clear();
      _currentStrokeNorm.clear();
      _livePointerNorm = null;
    });
    _sendDraw(HSBDrawConstants.typeClear);
  }

  void _jumpPage({required bool isFirst}) {
    final coordinator = context.read<DualModeRemoteCoordinator>();
    coordinator.screenClient.sendPayload({
      'action': isFirst ? 'page_home' : 'page_end',
      'page': isFirst ? 'first' : 'last',
    });
  }

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<DualModeRemoteCoordinator>();
    if (widget.isWide) {
      return _buildWideDuo(coordinator);
    }
    return _buildCompact(coordinator);
  }

  Widget _buildCompact(DualModeRemoteCoordinator coordinator) {
    final l10n = context.l10n;
    final isConnected = coordinator.isBrowserConnected;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        children: [
          // 1. 商务翻页双子大键 (120px 高)
          SizedBox(
            height: 118,
            child: Row(
              children: [
                Expanded(
                  child: _bigPageButton(
                    icon: CupertinoIcons.arrow_left_circle_fill,
                    label: l10n.pdfPrevPage,
                    tint: DuoPalette.brandBlue,
                    fillAlpha: 0.16,
                    onTap: () => coordinator.sendDPad(DPadDirection.left),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _bigPageButton(
                    icon: CupertinoIcons.arrow_right_circle_fill,
                    label: l10n.pdfNextPage,
                    tint: DuoPalette.accentRed,
                    fillAlpha: 0.20,
                    onTap: () => coordinator.sendDPad(DPadDirection.right),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. 4 等宽页面快速导航
          Row(
            children: [
              Expanded(
                child: _quickNavButton(
                  icon: CupertinoIcons.backward_end_fill,
                  label: l10n.pdfJumpFirst,
                  onTap: () => _jumpPage(isFirst: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickNavButton(
                  icon: CupertinoIcons.arrow_uturn_left,
                  label: l10n.pdfUndo,
                  onTap: _undo,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickNavButton(
                  icon: CupertinoIcons.trash_fill,
                  label: l10n.pdfClear,
                  onTap: _clear,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickNavButton(
                  icon: CupertinoIcons.forward_end_fill,
                  label: l10n.pdfJumpLast,
                  onTap: () => _jumpPage(isFirst: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3. 激光笔标题栏 + 状态胶囊 + 5 色圆点
          Row(
            children: [
              const Icon(
                CupertinoIcons.pencil_outline,
                size: 15,
                color: DuoPalette.accentRed,
              ),
              const SizedBox(width: 5),
              Text(
                l10n.pdfLaserTitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: (isConnected
                          ? DuoPalette.readyGreen
                          : DuoPalette.warmOrange)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isConnected ? l10n.pdfLinked : l10n.pdfOffline,
                  style: TextStyle(
                    color: isConnected
                        ? DuoPalette.readyGreen
                        : DuoPalette.warmOrange,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              _colorDotsRow(size: 20, spacing: 7),
            ],
          ),
          const SizedBox(height: 10),

          // 4. 实时激光聚光涂鸦画板
          Expanded(child: _laserDrawingCanvas()),
        ],
      ),
    );
  }

  Widget _buildWideDuo(DualModeRemoteCoordinator coordinator) {
    final l10n = context.l10n;
    return Column(
      children: [
        // 上区：16:9 同步激光笔与画板
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF191B22),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.rays,
                      size: 16,
                      color: DuoPalette.accentRed,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.pdfWideLaserTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _activeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _isLaserMode ? l10n.pdfLaserActive : l10n.pdfPermanentInk,
                        style: TextStyle(
                          color: _activeColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      l10n.pdfStrokeStats(
                        _completedStrokes.length,
                        _selectedWidth.toInt(),
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.56),
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(child: _laserDrawingCanvas()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 下区：左下翻页 + 右下色盘/线宽/激光切换/演讲计时器
        SizedBox(
          height: 204,
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF191B22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: _bigPageButton(
                                icon: CupertinoIcons.arrow_left_circle_fill,
                                label: l10n.pdfPrevPage,
                                tint: DuoPalette.brandBlue,
                                fillAlpha: 0.2,
                                isHorizontal: true,
                                onTap: () =>
                                    coordinator.sendDPad(DPadDirection.left),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _bigPageButton(
                                icon: CupertinoIcons.arrow_right_circle_fill,
                                label: l10n.pdfNextPage,
                                tint: DuoPalette.accentRed,
                                fillAlpha: 0.24,
                                isHorizontal: true,
                                onTap: () =>
                                    coordinator.sendDPad(DPadDirection.right),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _quickNavButton(
                              icon: CupertinoIcons.backward_end_fill,
                              label: l10n.pdfJumpFirst,
                              onTap: () => _jumpPage(isFirst: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _quickNavButton(
                              icon: CupertinoIcons.arrow_uturn_left,
                              label: l10n.pdfUndo,
                              onTap: _undo,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _quickNavButton(
                              icon: CupertinoIcons.trash_fill,
                              label: l10n.pdfClear,
                              onTap: _clear,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _quickNavButton(
                              icon: CupertinoIcons.forward_end_fill,
                              label: l10n.pdfJumpLast,
                              onTap: () => _jumpPage(isFirst: false),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF191B22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    children: [
                      // 色盘与线宽
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF232530),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  l10n.pdfBrushSettings,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                for (final w in [2.0, 4.0, 8.0])
                                  Padding(
                                    padding: const EdgeInsets.only(left: 5),
                                    child: GestureDetector(
                                      onTap: () =>
                                          setState(() => _selectedWidth = w),
                                      child: Container(
                                        width: 24,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: _selectedWidth == w
                                              ? DuoPalette.accentRed
                                                  .withValues(alpha: 0.28)
                                              : const Color(0xFF191B22),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${w.toInt()}',
                                            style: TextStyle(
                                              color: _selectedWidth == w
                                                  ? Colors.white
                                                  : Colors.white54,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _colorDotsRow(size: 22, spacing: 9),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 激光模式切换
                      TactilePressable(
                        onTap: () =>
                            setState(() => _isLaserMode = !_isLaserMode),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF232530),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isLaserMode
                                    ? CupertinoIcons.rays
                                    : CupertinoIcons.scribble,
                                size: 15,
                                color: _isLaserMode
                                    ? DuoPalette.accentRed
                                    : DuoPalette.brandBlue,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  _isLaserMode
                                      ? l10n.pdfLaserModeLabel
                                      : l10n.pdfInkModeLabel,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF191B22),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.commonSwitch,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 演讲计时器
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF232530),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.pdfTimerLabel,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.54),
                                      fontSize: 10,
                                    ),
                                  ),
                                  Text(
                                    _formattedTime,
                                    style: TextStyle(
                                      color: _isTimerRunning
                                          ? DuoPalette.readyGreen
                                          : Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              TactilePressable(
                                onTap: () => setState(
                                  () => _isTimerRunning = !_isTimerRunning,
                                ),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _isTimerRunning
                                        ? DuoPalette.warmOrange
                                        : DuoPalette.readyGreen,
                                  ),
                                  child: Icon(
                                    _isTimerRunning
                                        ? CupertinoIcons.pause_fill
                                        : CupertinoIcons.play_fill,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TactilePressable(
                                onTap: () => setState(() {
                                  _isTimerRunning = false;
                                  _elapsedSeconds = 0;
                                }),
                                child: Container(
                                  width: 32,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xFF191B22),
                                  ),
                                  child: const Icon(
                                    CupertinoIcons.arrow_counterclockwise,
                                    size: 14,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bigPageButton({
    required IconData icon,
    required String label,
    required Color tint,
    required double fillAlpha,
    bool isHorizontal = false,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        decoration: BoxDecoration(
          color: tint.withValues(alpha: fillAlpha),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
            width: 1.0,
          ),
        ),
        child: Center(
          child: isHorizontal
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 26, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 32, color: Colors.white),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _quickNavButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1D24),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.7,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorDotsRow({double size = 22, double spacing = 8}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _palette.length; i++) ...[
          if (i > 0) SizedBox(width: spacing),
          GestureDetector(
            onTap: () => setState(() => _selectedColorKey = _palette[i].$1),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: _palette[i].$2,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _selectedColorKey == _palette[i].$1
                      ? Colors.white
                      : Colors.transparent,
                  width: 2.2,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _laserDrawingCanvas() {
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        Offset toNorm(Offset local) => Offset(
          (local.dx / (size.width <= 0 ? 1 : size.width)).clamp(0.0, 1.0),
          (local.dy / (size.height <= 0 ? 1 : size.height)).clamp(0.0, 1.0),
        );

        return GestureDetector(
          onPanStart: (d) {
            final n = toNorm(d.localPosition);
            setState(() {
              _hasSentBegan = true;
              _currentStrokeNorm = [n];
              _livePointerNorm = n;
            });
            _sendDraw(HSBDrawConstants.typeBegan, norm: n);
          },
          onPanUpdate: (d) {
            final n = toNorm(d.localPosition);
            setState(() {
              _currentStrokeNorm.add(n);
              _livePointerNorm = n;
            });
            if (!_hasSentBegan) {
              _hasSentBegan = true;
              _sendDraw(HSBDrawConstants.typeBegan, norm: n);
            } else {
              _sendDraw(HSBDrawConstants.typeMoved, norm: n);
            }
          },
          onPanEnd: (_) {
            final endNorm = _livePointerNorm;
            setState(() {
              if (_currentStrokeNorm.isNotEmpty) {
                _completedStrokes.add(
                  _StrokeRecord(
                    points: List.of(_currentStrokeNorm),
                    color: _activeColor,
                    width: _selectedWidth,
                  ),
                );
                _currentStrokeNorm = [];
              }
              _hasSentBegan = false;
              _livePointerNorm = null;
            });
            _sendDraw(HSBDrawConstants.typeEnded, norm: endNorm);
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF1C1D24),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: CustomPaint(
                painter: _PDFLaserPainter(
                  strokes: _completedStrokes,
                  activeStroke: _currentStrokeNorm,
                  activeColor: _activeColor,
                  activeWidth: _selectedWidth,
                  livePointerNorm: _livePointerNorm,
                ),
                child: _completedStrokes.isEmpty && _currentStrokeNorm.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.draw_rounded,
                              size: 30,
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.l10n.pdfCanvasHint,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.42),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PDFLaserPainter extends CustomPainter {
  _PDFLaserPainter({
    required this.strokes,
    required this.activeStroke,
    required this.activeColor,
    required this.activeWidth,
    required this.livePointerNorm,
  });

  final List<_StrokeRecord> strokes;
  final List<Offset> activeStroke;
  final Color activeColor;
  final double activeWidth;
  final Offset? livePointerNorm;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(s.points.first.dx * size.width, s.points.first.dy * size.height);
      for (var i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx * size.width, s.points[i].dy * size.height);
      }
      canvas.drawPath(path, paint);
    }

    if (activeStroke.length >= 2) {
      final paint = Paint()
        ..color = activeColor
        ..strokeWidth = activeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(
          activeStroke.first.dx * size.width,
          activeStroke.first.dy * size.height,
        );
      for (var i = 1; i < activeStroke.length; i++) {
        path.lineTo(
          activeStroke[i].dx * size.width,
          activeStroke[i].dy * size.height,
        );
      }
      canvas.drawPath(path, paint);
    }

    if (livePointerNorm != null) {
      final center = Offset(
        livePointerNorm!.dx * size.width,
        livePointerNorm!.dy * size.height,
      );
      canvas.drawCircle(
        center,
        14,
        Paint()..color = activeColor.withValues(alpha: 0.32),
      );
      canvas.drawCircle(center, 5, Paint()..color = activeColor);
    }
  }

  @override
  bool shouldRepaint(covariant _PDFLaserPainter old) => true;
}
