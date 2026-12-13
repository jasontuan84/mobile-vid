import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/clip_transform.dart';
import '../../../domain/presets.dart';
import '../../../domain/project.dart';
import '../../../domain/timeline_ops.dart';
import '../../../domain/transform_ops.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';
import 'preview.dart';

/// Touch area around each handle, in logical pixels.
const _hitRadius = 22.0;

/// How far the rotate handles sit out from the corners, along each axis.
const _rotateOut = 14.0;

/// Edge handles hide when that edge is shorter than this on screen.
const _minEdgeForHandle = 72.0;

/// Room around the frame in transform mode, so handles at the frame edge
/// stay on screen and clear of the system back gesture.
const transformInset = 28.0;

/// The untransformed box of [c] in a frame of [frame] size.
BoxSize homeOf(Project project, Clip c, Size frame, PreviewEngine engine) {
  final found = project.find(c.id);
  final isBase =
      found != null && identical(found.track, Preview.baseTrackOf(project));
  return homeSize(
    Preview.aspectOf(c, engine),
    frame.width,
    frame.height,
    cover: isBase && project.fitMode == FitMode.fill,
  );
}

enum _Mode { none, move, corner, edge, rotate, pinch }

/// Box, handles and gestures for free transform of one clip, drawn over
/// the preview. [frame] is where the video frame sits in this widget.
///
/// - Corner squares resize and keep proportions; the opposite corner stays.
/// - Edge squares stretch one way; the opposite edge stays.
/// - Round handles off the corners turn the picture.
/// - Dragging inside moves it; two fingers anywhere move, resize evenly and
///   turn it together.
/// - Double tap inside resets it.
class TransformOverlay extends StatefulWidget {
  const TransformOverlay({
    super.key,
    required this.editor,
    required this.engine,
    required this.clipId,
    required this.frame,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final String clipId;
  final Rect frame;

  @override
  State<TransformOverlay> createState() => _TransformOverlayState();
}

class _TransformOverlayState extends State<TransformOverlay> {
  var _mode = _Mode.none;
  var _handle = 0;
  var _pointers = 0;

  /// Where the first finger touched, in frame pixels.
  var _down = Vec.zero;

  // Start of the current stretch of the gesture: transform, focal point,
  // and the recognizer's scale and rotation at that moment.
  TransformBox? _start;
  var _startFocal = Vec.zero;
  var _startScale = 1.0;
  var _startRotation = 0.0;

  /// From the finger to the handle it grabbed, so the handle does not jump.
  var _grabOffset = Vec.zero;

  var _guideV = false;
  var _guideH = false;
  var _snappedTurn = false;
  String? _readout;

  Clip? get _clip => widget.editor.project.find(widget.clipId)?.clip;

  TransformBox? _box() {
    final c = _clip;
    if (c == null) return null;
    final size = widget.frame.size;
    final home = homeOf(widget.editor.project, c, size, widget.engine);
    return TransformBox(c.transform, home, size.width, size.height);
  }

  Vec _toFrame(Offset local) =>
      Vec(local.dx - widget.frame.left, local.dy - widget.frame.top);

  /// The handle nearest [p] within reach, or the inside of the box.
  (_Mode, int, Vec) _hit(TransformBox b, Vec p) {
    var best = (_Mode.none, 0, Vec.zero);
    var bestDist = _hitRadius;
    void consider(_Mode mode, int i, Vec at) {
      final d = (at - p).length;
      if (d <= bestDist) {
        bestDist = d;
        best = (mode, i, at);
      }
    }

    for (var i = 0; i < 4; i++) {
      consider(_Mode.corner, i, b.at(cornerSigns[i]));
      consider(_Mode.rotate, i, _rotateHandle(b, i));
      if (_edgeVisible(b, i)) consider(_Mode.edge, i, b.at(edgeSigns[i]));
    }
    if (best.$1 == _Mode.none && b.contains(p)) return (_Mode.move, 0, p);
    return best;
  }

  void _rebase(TransformBox b, Offset focal, double scale, double rotation) {
    _start = b;
    _startFocal = _toFrame(focal);
    _startScale = scale;
    _startRotation = rotation;
  }

  void _onStart(ScaleStartDetails d) {
    final b = _box();
    if (b == null) return;
    widget.engine.pause();
    widget.editor.beginGesture();
    _pointers = d.pointerCount;
    _rebase(b, d.localFocalPoint, 1, 0);
    if (_pointers >= 2) {
      _mode = _Mode.pinch;
      return;
    }
    final (mode, i, at) = _hit(b, _down);
    _mode = mode;
    _handle = i;
    _grabOffset = at - _down;
  }

  void _onUpdate(ScaleUpdateDetails d) {
    final current = _box();
    if (current == null) return;
    if (d.pointerCount != _pointers) {
      // A finger joined or left: carry on from here.
      _pointers = d.pointerCount;
      _mode = _pointers >= 2
          ? _Mode.pinch
          : (_mode == _Mode.none ? _Mode.none : _Mode.move);
      _rebase(current, d.localFocalPoint, d.scale, d.rotation);
    }
    final b = _start;
    if (b == null || _mode == _Mode.none) return;
    final p = _toFrame(d.localFocalPoint);
    var t = switch (_mode) {
      _Mode.corner => dragCorner(b, _handle, p + _grabOffset),
      _Mode.edge => dragEdge(b, _handle, p + _grabOffset),
      _Mode.rotate => dragRotate(b, _startFocal + _grabOffset, p + _grabOffset),
      _Mode.move => pinch(b, _startFocal, p, 1, 0),
      _Mode.pinch => pinch(
        b,
        _startFocal,
        p,
        d.scale / _startScale,
        d.rotation - _startRotation,
      ),
      _Mode.none => b.t,
    };

    var turn = false, v = false, h = false;
    if (_mode == _Mode.rotate || _mode == _Mode.pinch) {
      final (deg, snapped) = snapRotation(t.rotation);
      t = t.copyWith(rotation: deg);
      turn = snapped && _mode == _Mode.rotate;
    }
    if (_mode == _Mode.pinch || _mode == _Mode.corner) t = snapScale(t);
    if (_mode == _Mode.move || _mode == _Mode.pinch) {
      final s = snapCenter(TransformBox(t, b.home, b.frameW, b.frameH), 6);
      t = s.t;
      v = s.vertical;
      h = s.horizontal;
    }
    if ((v && !_guideV) || (h && !_guideH) || (turn && !_snappedTurn)) {
      HapticFeedback.selectionClick();
    }

    final readout = switch (_mode) {
      _Mode.rotate => '${t.rotation.round()}°',
      _Mode.corner ||
      _Mode.pinch => '${(t.scaleX * 100).round()}%  ·  ${t.rotation.round()}°',
      _Mode.edge =>
        '${(t.scaleX * 100).round()}% × ${(t.scaleY * 100).round()}%',
      _ => null,
    };
    setState(() {
      _guideV = v;
      _guideH = h;
      _snappedTurn = turn;
      _readout = readout;
    });
    final editor = widget.editor;
    editor.updateGesture(
      updateClip(
        editor.project,
        widget.clipId,
        (c) => c.copyWith(transform: t),
      ),
    );
  }

  void _onEnd(ScaleEndDetails d) {
    widget.editor.endGesture();
    setState(() {
      _mode = _Mode.none;
      _start = null;
      _guideV = _guideH = _snappedTurn = false;
      _readout = null;
    });
  }

  void _onDoubleTap() {
    final b = _box();
    if (b == null || !b.contains(_down)) return;
    widget.editor.update(
      widget.clipId,
      (c) => c.copyWith(transform: ClipTransform.identity),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        if (_pointers == 0 || _mode == _Mode.none) {
          _down = _toFrame(e.localPosition);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: _onStart,
        onScaleUpdate: _onUpdate,
        onScaleEnd: _onEnd,
        onDoubleTap: _onDoubleTap,
        child: ListenableBuilder(
          listenable: widget.editor,
          builder: (context, _) {
            final b = _box();
            return CustomPaint(
              size: Size.infinite,
              painter: b == null
                  ? null
                  : _HandlesPainter(
                      palette: Brand.of(context),
                      box: b,
                      frame: widget.frame,
                      guideV: _guideV,
                      guideH: _guideH,
                      readout: _readout,
                      active: _mode,
                      handle: _handle,
                    ),
            );
          },
        ),
      ),
    );
  }
}

Vec _rotateHandle(TransformBox b, int i) {
  final s = cornerSigns[i];
  return b.toFrame(
    Vec(s.x * (b.width / 2 + _rotateOut), s.y * (b.height / 2 + _rotateOut)),
  );
}

bool _edgeVisible(TransformBox b, int i) =>
    (edgeSigns[i].x != 0 ? b.height : b.width) >= _minEdgeForHandle;

class _HandlesPainter extends CustomPainter {
  _HandlesPainter({
    required this.palette,
    required this.box,
    required this.frame,
    required this.guideV,
    required this.guideH,
    required this.readout,
    required this.active,
    required this.handle,
  });

  final BrandPalette palette;

  final TransformBox box;
  final Rect frame;
  final bool guideV;
  final bool guideH;
  final String? readout;
  final _Mode active;
  final int handle;

  static const _guide = Color(0xFFFF4FD8);

  Offset _o(Vec v) => Offset(frame.left + v.x, frame.top + v.y);

  @override
  void paint(Canvas canvas, Size size) {
    final b = box;
    final guide = Paint()
      ..color = _guide
      ..strokeWidth = 1;
    if (guideV) {
      canvas.drawLine(
        Offset(frame.center.dx, frame.top),
        Offset(frame.center.dx, frame.bottom),
        guide,
      );
    }
    if (guideH) {
      canvas.drawLine(
        Offset(frame.left, frame.center.dy),
        Offset(frame.right, frame.center.dy),
        guide,
      );
    }

    // Outline, with a dark halo so it shows on bright pictures too.
    final corners = [for (final s in cornerSigns) _o(b.at(s))];
    final outline = Path()..addPolygon(corners, true);
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white,
    );

    final angle = b.t.radians;
    for (var i = 0; i < 4; i++) {
      if (_edgeVisible(b, i)) {
        _square(canvas, _o(b.at(edgeSigns[i])), 9, angle, _on(_Mode.edge, i));
      }
    }
    for (var i = 0; i < 4; i++) {
      _square(canvas, corners[i], 11, angle, _on(_Mode.corner, i));
      _rotateBadge(canvas, _o(_rotateHandle(b, i)), _on(_Mode.rotate, i));
    }
    if (readout != null) _label(canvas, size, corners);
  }

  bool _on(_Mode mode, int i) => active == mode && handle == i;

  void _square(Canvas canvas, Offset c, double side, double angle, bool on) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: side, height: side),
      const Radius.circular(2),
    );
    canvas.drawRRect(r, Paint()..color = on ? Brand.coral : Colors.white);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.5),
    );
    canvas.restore();
  }

  void _rotateBadge(Canvas canvas, Offset c, bool on) {
    canvas.drawCircle(
      c,
      11,
      Paint()..color = on ? Brand.coral : palette.surfaceHighest,
    );
    canvas.drawCircle(
      c,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = on ? Colors.white : Brand.coral,
    );
    const icon = Icons.rotate_right;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 14,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  /// Size or angle above the box while it changes.
  void _label(Canvas canvas, Size size, List<Offset> corners) {
    final tp = TextPainter(
      text: TextSpan(
        text: readout,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final top = corners.map((c) => c.dy).reduce(math.min);
    final cx = corners.map((c) => c.dx).reduce((a, b) => a + b) / 4;
    final w = tp.width + 16, h = tp.height + 8;
    final pill = Rect.fromLTWH(
      (cx - w / 2).clamp(4, math.max(4, size.width - w - 4)),
      (top - h - 30).clamp(4, math.max(4, size.height - h - 4)),
      w,
      h,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pill, Radius.circular(h / 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.7),
    );
    tp.paint(canvas, pill.topLeft + const Offset(8, 4));
  }

  @override
  bool shouldRepaint(_HandlesPainter old) =>
      old.palette != palette ||
      old.box.t != box.t ||
      old.box.home != box.home ||
      old.frame != frame ||
      old.guideV != guideV ||
      old.guideH != guideH ||
      old.readout != readout ||
      old.active != active ||
      old.handle != handle;
}
