import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

/// 1:1 复刻原生 iOS `TanghuluLaunchAnimationView.swift` 糖葫芦拟人入场动画：
/// 小人（糖葫芦拟人）从远处迎面踏步走向屏幕正中，
/// 到达正中后双脚收拢隐去，竹签向下自然延伸，
/// 外围舒展白色遥控器线框与顶部信号波，中心浮现极简播放键，完整蜕变为 App 图标。
class LaunchAnimationView extends StatefulWidget {
  const LaunchAnimationView({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<LaunchAnimationView> createState() => _LaunchAnimationViewState();
}

class _LaunchAnimationViewState extends State<LaunchAnimationView>
    with TickerProviderStateMixin {
  static const Color _backgroundColor = Color.fromARGB(255, 34, 34, 34);
  static const Color _hawthornRed = Color.fromARGB(255, 224, 36, 56);

  // 总时长 2850ms，与原生 SwiftUI 时间线完全一致
  static const double _totalMs = 2850.0;

  late final AnimationController _timeline;
  late final AnimationController _dismissCtrl;

  // Step 1 (0 ~ 1100ms): 从远处迎面走来 + 8 步踏步
  late final Animation<double> _approach;
  late final Animation<double> _walk;

  // Step 2 (1100 ~ 1450ms): 双脚收拢隐去，竹签延伸到底端 285
  late final Animation<double> _retract;

  // Step 3 (1450 ~ 2100ms): 遥控器外框线条展开、信号波发射、播放键显现
  late final Animation<double> _reveal;

  // Step 4 (2400 ~ 2800ms): 图标成型微光定格后平滑放大淡出进入主页
  late final Animation<double> _autoDismiss;

  bool _finished = false;
  bool _earlyDismissing = false;

  @override
  void initState() {
    super.initState();
    _timeline = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2850),
    );
    _dismissCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );

    _approach = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(
        0.0,
        1100.0 / _totalMs,
        curve: Cubic(0.25, 0.1, 0.25, 1.0),
      ),
    );
    _walk = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(0.0, 1100.0 / _totalMs, curve: Curves.linear),
    );
    _retract = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(
        1100.0 / _totalMs,
        1450.0 / _totalMs,
        curve: Curves.easeInOut,
      ),
    );
    _reveal = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(
        1450.0 / _totalMs,
        2100.0 / _totalMs,
        curve: Curves.easeInOut,
      ),
    );
    _autoDismiss = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(
        2400.0 / _totalMs,
        2800.0 / _totalMs,
        curve: Curves.easeInOut,
      ),
    );

    _timeline.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _completeOnce();
      }
    });
    _dismissCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _completeOnce();
      }
    });

    _timeline.forward();
  }

  void _completeOnce() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onFinished();
  }

  void _finishEarly() {
    if (_finished || _earlyDismissing) return;
    _earlyDismissing = true;
    _timeline.stop();
    _dismissCtrl.forward();
  }

  @override
  void dispose() {
    _timeline.dispose();
    _dismissCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finishEarly,
      child: ColoredBox(
        color: _backgroundColor,
        child: Center(
          child: AnimatedBuilder(
            animation: Listenable.merge([_timeline, _dismissCtrl]),
            builder: (context, _) {
              final approachProgress = _approach.value;
              final legsRetracted = _retract.value;
              // 1.1s 内完成 0 -> 8π 踏步；收脚阶段随 legsRetracted 归零收敛
              final walkCycle = legsRetracted > 0
                  ? 0.0
                  : _walk.value * math.pi * 8.0;

              final dismissProgress = _earlyDismissing
                  ? Curves.easeInOut.transform(_dismissCtrl.value)
                  : _autoDismiss.value;

              final revealProgress = _reveal.value;

              final overallScale = 1.0 + 0.08 * dismissProgress;
              final overallOpacity = (1.0 - dismissProgress).clamp(0.0, 1.0);

              final coreScale = legsRetracted < 1.0
                  ? (0.16 + 0.84 * approachProgress)
                  : 1.0;
              final coreOffsetX = legsRetracted < 1.0
                  ? math.sin(walkCycle) * 2.5
                  : 0.0;
              final coreOffsetY = (1.0 - approachProgress) * -60.0 +
                  (legsRetracted < 1.0 ? math.sin(walkCycle).abs() * -5.0 : 0.0);
              final coreOpacity = legsRetracted < 1.0
                  ? math.min(1.0, approachProgress * 2.5)
                  : 1.0;

              return Opacity(
                opacity: overallOpacity,
                child: Transform.scale(
                  scale: overallScale,
                  child: SizedBox(
                    width: 320,
                    height: 320,
                    child: Center(
                      child: SizedBox(
                        width: 140,
                        height: 320,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // 1 & 2. 遥控器圆角矩形白线外框 + 顶部两道发射信号弧线
                            CustomPaint(
                              size: const Size(140, 320),
                              painter: _RemoteFrameAndSignalPainter(
                                frameTrim: revealProgress,
                                signalTrim: revealProgress,
                              ),
                            ),
                            // 3 & 4. 糖葫芦拟人核心（竹签、三颗山楂球、迎面双腿、中心播放键）
                            Opacity(
                              opacity: coreOpacity,
                              child: Transform.translate(
                                offset: Offset(coreOffsetX, coreOffsetY),
                                child: Transform.scale(
                                  scale: coreScale,
                                  child: CustomPaint(
                                    size: const Size(140, 320),
                                    painter: _TanghuluFigurePainter(
                                      color: _hawthornRed,
                                      walkCycle: walkCycle,
                                      legsRetracted: legsRetracted,
                                      playButtonOpacity: revealProgress,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RemoteFrameAndSignalPainter extends CustomPainter {
  const _RemoteFrameAndSignalPainter({
    required this.frameTrim,
    required this.signalTrim,
  });

  final double frameTrim;
  final double signalTrim;

  @override
  void paint(Canvas canvas, Size size) {
    if (frameTrim <= 0 && signalTrim <= 0) return;

    final whiteStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. 遥控器外围圆角矩形白线轮廓（140x320, cornerRadius: 32）
    if (frameTrim > 0) {
      final rrect = RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(32),
      );
      final framePath = Path()..addRRect(rrect);
      _drawTrimmedPath(canvas, framePath, frameTrim, whiteStroke);
    }

    // 2. 顶部发射信号弧线（置于遥控器框内顶部，对齐 App 图标比例）
    if (signalTrim > 0) {
      const startAngle = 225.0 * math.pi / 180.0;
      const sweepAngle = 90.0 * math.pi / 180.0;
      final signalCenter = Offset(size.width / 2, 54.0);

      // 外弧
      final outerArc = Path()
        ..addArc(
          Rect.fromCircle(center: signalCenter, radius: 28.0),
          startAngle,
          sweepAngle,
        );
      _drawTrimmedPath(canvas, outerArc, signalTrim, whiteStroke);

      // 内弧
      final innerArc = Path()
        ..addArc(
          Rect.fromCircle(center: signalCenter, radius: 16.0),
          startAngle,
          sweepAngle,
        );
      _drawTrimmedPath(canvas, innerArc, signalTrim, whiteStroke);
    }
  }

  void _drawTrimmedPath(Canvas canvas, Path path, double trim, Paint paint) {
    final t = trim.clamp(0.0, 1.0);
    if (t <= 0) return;
    if (t >= 1.0) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final PathMetric metric in path.computeMetrics()) {
      final extract = metric.extractPath(0, metric.length * t);
      canvas.drawPath(extract, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RemoteFrameAndSignalPainter oldDelegate) =>
      oldDelegate.frameTrim != frameTrim ||
      oldDelegate.signalTrim != signalTrim;
}

class _TanghuluFigurePainter extends CustomPainter {
  const _TanghuluFigurePainter({
    required this.color,
    required this.walkCycle,
    required this.legsRetracted,
    required this.playButtonOpacity,
  });

  final Color color;
  final double walkCycle;
  final double legsRetracted;
  final double playButtonOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2; // 70
    final cy = size.height / 2; // 160

    final stickPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final circlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    // 1. 竹签中轴（y: 52 -> 252 + 33 * legsRetracted，底部随收脚向下延伸）
    final bottomY = 252.0 + 33.0 * legsRetracted;
    canvas.drawLine(Offset(cx, 52.0), Offset(cx, bottomY), stickPaint);

    // 2. 三颗糖葫芦球（直径 64 -> 半径 32，间距 64，先底色遮罩内部竹签，再朱砂红描边，与图标一致）
    final fillPaint = Paint()
      ..color = const Color.fromARGB(255, 34, 34, 34)
      ..style = PaintingStyle.fill;
    for (final ballY in [cy - 64.0, cy, cy + 64.0]) {
      canvas.drawCircle(Offset(cx, ballY), 32.0, fillPaint);
      canvas.drawCircle(Offset(cx, ballY), 32.0, circlePaint);
    }

    // 3. 中间球内部的极简白色播放键（frame 18x20, offset x: +2）
    if (playButtonOpacity > 0) {
      final playPaint = Paint()
        ..color = Colors.white.withValues(alpha: playButtonOpacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;
      final playLeft = cx + 2.0 - 9.0;
      final playTop = cy - 10.0;
      final triangle = Path()
        ..moveTo(playLeft, playTop)
        ..lineTo(playLeft + 18.0, cy)
        ..lineTo(playLeft, playTop + 20.0)
        ..close();
      canvas.drawPath(triangle, playPaint);
    }

    // 4. 迎面行走双腿（legsRetracted < 1.0 时绘制）
    if (legsRetracted < 1.0) {
      final retractFactor = 1.0 - legsRetracted;
      final baseLength = 26.0 * retractFactor;

      final cycleSin = math.sin(walkCycle);
      final leftStep = cycleSin * retractFactor;
      final rightStep = -cycleSin * retractFactor;

      final leftLength = baseLength + leftStep * 4.5;
      final rightLength = baseLength + rightStep * 4.5;

      final leftRad = (-10.0 - leftStep * 8.0) * math.pi / 180.0;
      final rightRad = (10.0 + rightStep * 8.0) * math.pi / 180.0;

      // 左腿与脚掌
      const leftHip = Offset(57.0, 252.0);
      final leftFoot = Offset(
        leftHip.dx + math.sin(leftRad) * leftLength,
        leftHip.dy + math.cos(leftRad) * leftLength,
      );
      final leftLegPath = Path()
        ..moveTo(leftHip.dx, leftHip.dy)
        ..lineTo(leftFoot.dx, leftFoot.dy)
        ..lineTo(leftFoot.dx - 5.0 * retractFactor, leftFoot.dy + 1.0);
      canvas.drawPath(leftLegPath, stickPaint);

      // 右腿与脚掌
      const rightHip = Offset(83.0, 252.0);
      final rightFoot = Offset(
        rightHip.dx + math.sin(rightRad) * rightLength,
        rightHip.dy + math.cos(rightRad) * rightLength,
      );
      final rightLegPath = Path()
        ..moveTo(rightHip.dx, rightHip.dy)
        ..lineTo(rightFoot.dx, rightFoot.dy)
        ..lineTo(rightFoot.dx + 5.0 * retractFactor, rightFoot.dy + 1.0);
      canvas.drawPath(rightLegPath, stickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TanghuluFigurePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.walkCycle != walkCycle ||
      oldDelegate.legsRetracted != legsRetracted ||
      oldDelegate.playButtonOpacity != playButtonOpacity;
}
