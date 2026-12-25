import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../../domain/models/remote_constants.dart';

/// `hsbtvbrowser` 专有大屏控制指令封装（移植自 `HSBScreenCommands.swift`）
class HSBScreenCommand {
  const HSBScreenCommand._(this._payload);
  final Map<String, dynamic> _payload;

  factory HSBScreenCommand.button(String action) =>
      HSBScreenCommand._({'action': action});

  factory HSBScreenCommand.pan(double dx, double dy) => HSBScreenCommand._({
    'action': HSBActions.macPan,
    'dx': dx * HSBRemoteConstants.browserCursorScale,
    'dy': dy * HSBRemoteConstants.browserCursorScale,
  });

  factory HSBScreenCommand.tap({int mode = 1, Offset? point}) =>
      HSBScreenCommand._({
        'action': HSBActions.macTap,
        'mode': mode,
        if (point != null) 'x': point.dx,
        if (point != null) 'y': point.dy,
      });

  factory HSBScreenCommand.scroll(double dx, double dy) => HSBScreenCommand._({
    'action': HSBActions.macScroll,
    'dx': dx * HSBRemoteConstants.browserScrollScale,
    'dy': dy * HSBRemoteConstants.browserScrollScale,
  });

  factory HSBScreenCommand.drag({
    required DragState state,
    required double dx,
    required double dy,
  }) => HSBScreenCommand._({
    'action': HSBActions.macDrag,
    'state': state.value,
    'dx': dx,
    'dy': dy,
  });

  factory HSBScreenCommand.openUrl(String url) =>
      HSBScreenCommand._({'action': HSBActions.openUrl, 'url': url});

  factory HSBScreenCommand.pageAction(PageAction action) =>
      HSBScreenCommand._({'action': action.actionName});

  factory HSBScreenCommand.zoom(double scale) =>
      HSBScreenCommand._({'action': HSBActions.zoom, 'scale': scale});

  factory HSBScreenCommand.executeJS(String script) =>
      HSBScreenCommand._({'action': HSBActions.executeJS, 'js': script});

  factory HSBScreenCommand.media(MediaAction action, {double? value}) =>
      HSBScreenCommand._({
        'action': action.actionName,
        'value': ?value,
      });

  factory HSBScreenCommand.volume(String action, {double? value}) =>
      HSBScreenCommand._({'action': action, 'value': ?value});

  factory HSBScreenCommand.pdfDraw({
    required String type,
    double? x,
    double? y,
    String? color,
    double? width,
    bool? isLaser,
  }) => HSBScreenCommand._({
    'action': HSBActions.pdfDraw,
    'type': type,
    'x': ?x,
    'y': ?y,
    'color': ?color,
    'width': ?width,
    'isLaser': ?isLaser,
  });

  factory HSBScreenCommand.translationResult({
    required String requestId,
    required String result,
  }) => HSBScreenCommand._({
    'action': HSBActions.translationResult,
    'requestId': requestId,
    'result': result,
  });

  factory HSBScreenCommand.translationBlocksResult({
    required String requestId,
    required Map<String, String> translationMap,
  }) => HSBScreenCommand._({
    'action': HSBActions.translationBlocksResult,
    'requestId': requestId,
    'translationMap': translationMap,
  });

  factory HSBScreenCommand.raw(Map<String, dynamic> payload) =>
      HSBScreenCommand._(payload);

  Map<String, dynamic> toMap() => Map<String, dynamic>.from(_payload);

  Uint8List toJsonBytes() => Uint8List.fromList(utf8.encode(jsonEncode(_payload)));
}
