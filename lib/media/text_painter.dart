import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/project.dart';

/// Draws a text clip into a frame of [size]. The preview and the export
/// both use this, so text looks the same in both.
void paintTextClip(Canvas canvas, Size size, Clip clip) {
  final text = clip.text;
  if (text == null || text.isEmpty) return;
  final style = clip.textStyle;
  final fontSize = size.height * style.sizeFraction;
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: fontSize,
        height: 1.2,
        color: Color(style.color),
        fontWeight: style.bold ? FontWeight.w800 : FontWeight.w500,
        shadows: style.background >> 24 == 0
            ? [
                Shadow(
                  blurRadius: fontSize * 0.15,
                  color: const Color(0x99000000),
                ),
              ]
            : null,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: size.width * 0.9);
  final center = Offset(style.x * size.width, style.y * size.height);
  final topLeft = center - Offset(painter.width / 2, painter.height / 2);
  if (style.background >> 24 != 0) {
    final pad = fontSize * 0.3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (topLeft & painter.size).inflate(pad),
        Radius.circular(pad),
      ),
      Paint()..color = Color(style.background),
    );
  }
  painter.paint(canvas, topLeft);
  painter.dispose();
}

/// Renders a text clip to a transparent PNG of the export frame size.
Future<List<int>> renderTextClipPng(Clip clip, int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  paintTextClip(canvas, Size(width.toDouble(), height.toDouble()), clip);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Paints one text clip over a preview frame.
class TextClipPainter extends CustomPainter {
  TextClipPainter(this.clip);

  final Clip clip;

  @override
  void paint(Canvas canvas, Size size) => paintTextClip(canvas, size, clip);

  @override
  bool shouldRepaint(TextClipPainter old) => !identical(old.clip, clip);
}
