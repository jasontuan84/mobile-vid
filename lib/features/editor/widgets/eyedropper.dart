import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/transform_ops.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../chroma_shader.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';
import 'transform_overlay.dart' show homeOf;

/// Picks a clip's backdrop color from the preview. Touch and drag: a
/// loupe above the finger magnifies the clip's own pixels (before effects
/// and other channels), and lifting the finger takes the color under the
/// crosshair.
class Eyedropper extends StatefulWidget {
  const Eyedropper({
    super.key,
    required this.editor,
    required this.engine,
    required this.clipId,
    required this.frame,
    required this.onPicked,
    required this.onCancel,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final String clipId;

  /// Where the video frame sits in this widget.
  final Rect frame;
  final ValueChanged<int> onPicked;
  final VoidCallback onCancel;

  @override
  State<Eyedropper> createState() => _EyedropperState();
}

class _EyedropperState extends State<Eyedropper> {
  ui.Image? _image;
  Uint8List? _px;
  var _loading = true;

  /// Finger position in this widget, and the source pixel under it.
  Offset? _finger;
  (int, int)? _pixel;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = widget.editor.project.find(widget.clipId)?.clip;
    if (c == null) return;
    final t = widget.engine.position.value.clamp(c.startUs, c.endUs - 1);
    final image = await sourceFrame(widget.editor, c, t);
    final px = image == null ? null : await rgbaOf(image);
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _image = image;
      _px = px;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  /// The source pixel shown at [local], or null outside the clip.
  (int, int)? _pixelAt(Offset local) {
    final image = _image;
    final c = widget.editor.project.find(widget.clipId)?.clip;
    if (image == null || c == null) return null;
    final size = widget.frame.size;
    final home = homeOf(widget.editor.project, c, size, widget.engine);
    final box = TransformBox(c.transform, home, size.width, size.height);
    final l = box.toLocal(
      Vec(local.dx - widget.frame.left, local.dy - widget.frame.top),
    );
    var u = l.x / box.width + 0.5, v = l.y / box.height + 0.5;
    if (u < 0 || u > 1 || v < 0 || v > 1) return null;
    if (c.transform.flipX) u = 1 - u;
    if (c.transform.flipY) v = 1 - v;
    return (
      (u * image.width).floor().clamp(0, image.width - 1),
      (v * image.height).floor().clamp(0, image.height - 1),
    );
  }

  /// Mean color of the 3x3 pixels around [p], 0xRRGGBB.
  int? _colorAt((int, int)? p) {
    final px = _px, image = _image;
    if (p == null || px == null || image == null) return null;
    var r = 0, g = 0, b = 0, n = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final x = p.$1 + dx, y = p.$2 + dy;
        if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
        final i = (y * image.width + x) * 4;
        r += px[i];
        g += px[i + 1];
        b += px[i + 2];
        n++;
      }
    }
    return (r ~/ n) << 16 | (g ~/ n) << 8 | (b ~/ n);
  }

  void _move(Offset local) {
    final pixel = _pixelAt(local);
    if (pixel != null && pixel != _pixel) HapticFeedback.selectionClick();
    setState(() {
      _finger = local;
      _pixel = pixel;
    });
  }

  void _lift() {
    final color = _colorAt(_pixel);
    setState(() => _finger = null);
    if (color != null) widget.onPicked(color);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = _colorAt(_pixel);
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: _loading ? null : (d) => _move(d.localPosition),
          onPanUpdate: _loading ? null : (d) => _move(d.localPosition),
          onPanEnd: _loading ? null : (_) => _lift(),
          onPanCancel: () => setState(() => _finger = null),
          child: CustomPaint(
            painter: _LoupePainter(
              palette: Brand.of(context),
              image: _image,
              finger: _finger,
              pixel: _pixel,
              color: color,
            ),
          ),
        ),
        // Out of the loupe's way while picking.
        if (_finger == null)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                color: Colors.black.withValues(alpha: 0.75),
                shape: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loading)
                        const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        const Icon(Icons.colorize, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        l10n.pickHint,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.cancel,
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onCancel,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LoupePainter extends CustomPainter {
  _LoupePainter({
    required this.palette,
    required this.image,
    required this.finger,
    required this.pixel,
    required this.color,
  });

  final BrandPalette palette;
  final ui.Image? image;
  final Offset? finger;
  final (int, int)? pixel;
  final int? color;

  static const _radius = 48.0;

  /// Source pixels across the loupe.
  static const _span = 13;

  @override
  void paint(Canvas canvas, Size size) {
    final image = this.image, finger = this.finger, pixel = this.pixel;
    if (image == null || finger == null) return;
    // Above the finger, which would hide the spot; kept on screen.
    final c = Offset(
      finger.dx.clamp(
        _radius + 4,
        math.max(_radius + 4, size.width - _radius - 4),
      ),
      math.max(_radius + 4, finger.dy - _radius - 44),
    );
    final circle = Rect.fromCircle(center: c, radius: _radius);
    canvas.drawCircle(
      c + const Offset(0, 2),
      _radius + 3,
      Paint()..color = Colors.black.withValues(alpha: 0.4),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawRect(circle, Paint()..color = palette.timeline);
    if (pixel != null) {
      final half = _span / 2;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(
          pixel.$1 + 0.5 - half,
          pixel.$2 + 0.5 - half,
          _span.toDouble(),
          _span.toDouble(),
        ),
        circle,
        Paint()..filterQuality = FilterQuality.none,
      );
      // The center pixel.
      final cell = _radius * 2 / _span;
      canvas.drawRect(
        Rect.fromCenter(center: c, width: cell, height: cell),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
    }
    canvas.restore();
    final ring = color == null
        ? palette.outlineStrong
        : Color(0xFF000000 | color!);
    canvas.drawCircle(
      c,
      _radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = ring,
    );
    canvas.drawCircle(
      c,
      _radius + 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white,
    );
    if (color != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: '#${color!.toRadixString(16).padLeft(6, '0').toUpperCase()}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pill = Rect.fromCenter(
        center: c + const Offset(0, _radius + 16),
        width: tp.width + 14,
        height: tp.height + 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2)),
        Paint()..color = Colors.black.withValues(alpha: 0.75),
      );
      tp.paint(canvas, pill.topLeft + const Offset(7, 3));
    }
  }

  @override
  bool shouldRepaint(_LoupePainter old) =>
      old.palette != palette ||
      old.image != image ||
      old.finger != finger ||
      old.pixel != pixel ||
      old.color != color;
}
