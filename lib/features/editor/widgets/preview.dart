import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../domain/color_effect.dart';
import '../../../domain/presets.dart';
import '../../../domain/project.dart';
import '../../../media/text_painter.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';

/// The video frame at the playhead, in the project's aspect ratio.
class Preview extends StatelessWidget {
  const Preview({
    super.key,
    required this.editor,
    required this.engine,
    this.compareOriginal = false,
  });

  final EditorController editor;
  final PreviewEngine engine;

  /// Draws clips without color effects, for "hold to compare".
  final bool compareOriginal;

  @override
  Widget build(BuildContext context) {
    final project = editor.project;
    return Center(
      child: AspectRatio(
        aspectRatio: project.aspect.ratio,
        child: ClipRect(
          child: ColoredBox(
            color: Colors.black,
            child: LayoutBuilder(
              builder: (context, box) => ListenableBuilder(
                listenable: Listenable.merge([engine, engine.position]),
                builder: (context, _) => Stack(
                  fit: StackFit.expand,
                  children: _layers(
                    project,
                    engine.position.value,
                    box.biggest,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _layers(Project project, int t, Size frame) {
    final visual = project.tracks.reversed
        .where((tr) => tr.kind.isVisual && !tr.hidden)
        .toList();
    final base = visual.where((tr) => tr.kind != ClipKind.text).firstOrNull;
    final out = <Widget>[];
    for (final track in visual) {
      final isBase = identical(track, base);
      final layer = _trackAt(project, track, t, frame, isBase);
      if (layer != null) out.add(layer);
    }
    return out;
  }

  /// The track's picture at [t], including a transition in progress.
  Widget? _trackAt(
    Project project,
    Track track,
    int t,
    Size frame,
    bool isBase,
  ) {
    final clips = track.clips;
    for (var i = 0; i < clips.length - 1; i++) {
      final a = clips[i], tr = a.transitionOut;
      if (tr == null) continue;
      final b = clips[i + 1];
      final half = tr.durationUs ~/ 2;
      if (t >= a.endUs - half && t < a.endUs + half) {
        final p = (t - (a.endUs - half)) / tr.durationUs;
        return TransitionView(
          type: tr.type,
          progress: p.clamp(0, 1),
          from: _clip(project, a, frame, isBase),
          to: _clip(project, b, frame, isBase),
        );
      }
    }
    final c = track.clipAt(t);
    return c == null ? null : _clip(project, c, frame, isBase);
  }

  Widget _clip(Project project, Clip c, Size frame, bool isBase) {
    if (c.kind == ClipKind.text) {
      return CustomPaint(painter: TextClipPainter(c), size: frame);
    }
    final Widget media;
    if (c.kind == ClipKind.video) {
      final ctrl = engine.videoOf(c.id);
      media = ctrl == null
          ? const SizedBox.shrink()
          : SizedBox(
              width: ctrl.value.size.width,
              height: ctrl.value.size.height,
              child: VideoPlayer(ctrl),
            );
    } else {
      media = Image.file(
        File(editor.mediaPath(c.media!)),
        cacheWidth: 1080,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    Widget placed = isBase
        ? _placeBase(project.fitMode, media, c)
        : FittedBox(fit: BoxFit.contain, child: media);
    if (!compareOriginal && c.effect != ColorEffect.none) {
      placed = ColorFiltered(
        colorFilter: ColorFilter.matrix(
          c.effect.matrixAt(c.effectIntensity).values,
        ),
        child: placed,
      );
    }
    return SizedBox.fromSize(size: frame, child: placed);
  }

  Widget _placeBase(FitMode mode, Widget media, Clip c) => switch (mode) {
    FitMode.fit => FittedBox(fit: BoxFit.contain, child: media),
    FitMode.fill => FittedBox(
      fit: BoxFit.cover,
      clipBehavior: ui.Clip.hardEdge,
      child: media,
    ),
    FitMode.blur => Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: ui.Clip.hardEdge,
            child: media,
          ),
        ),
        FittedBox(fit: BoxFit.contain, child: media),
      ],
    ),
  };
}

/// One transition between two pictures at [progress] 0–1. Each matches
/// the FFmpeg xfade transition used on export.
class TransitionView extends StatelessWidget {
  const TransitionView({
    super.key,
    required this.type,
    required this.progress,
    required this.from,
    required this.to,
  });

  final TransitionType type;
  final double progress;
  final Widget from;
  final Widget to;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: switch (type) {
            TransitionType.fade => [from, Opacity(opacity: p, child: to)],
            TransitionType.dipBlack => _dip(Colors.black),
            TransitionType.dipWhite => _dip(Colors.white),
            TransitionType.slideLeft => [
              Transform.translate(offset: Offset(-p * w, 0), child: from),
              Transform.translate(offset: Offset((1 - p) * w, 0), child: to),
            ],
            TransitionType.slideRight => [
              Transform.translate(offset: Offset(p * w, 0), child: from),
              Transform.translate(offset: Offset(-(1 - p) * w, 0), child: to),
            ],
            TransitionType.pushUp => [
              Transform.translate(offset: Offset(0, -p * h), child: from),
              Transform.translate(offset: Offset(0, (1 - p) * h), child: to),
            ],
            TransitionType.wipe => [
              to,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(0, 0, w * (1 - p), h)),
                child: from,
              ),
            ],
            TransitionType.zoomIn => [
              to,
              Opacity(
                opacity: 1 - p,
                child: Transform.scale(scale: 1 + p, child: from),
              ),
            ],
            TransitionType.blur => [
              Opacity(
                opacity: 1 - p,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: p * 20,
                    sigmaY: p * 20,
                  ),
                  child: from,
                ),
              ),
              Opacity(
                opacity: p,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: (1 - p) * 20,
                    sigmaY: (1 - p) * 20,
                  ),
                  child: to,
                ),
              ),
            ],
            TransitionType.circle => [
              from,
              ClipOval(
                clipper: _CircleClipper(
                  Offset(w / 2, h / 2),
                  p * math.sqrt(w * w + h * h) / 2,
                ),
                child: to,
              ),
            ],
          },
        );
      },
    );
  }

  List<Widget> _dip(Color color) {
    final first = progress < 0.5;
    final shade = first ? progress * 2 : (1 - progress) * 2;
    return [
      first ? from : to,
      ColoredBox(color: color.withValues(alpha: shade.clamp(0, 1))),
    ];
  }
}

class _RectClipper extends CustomClipper<Rect> {
  _RectClipper(this.rect);

  final Rect rect;

  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClipper old) => old.rect != rect;
}

class _CircleClipper extends CustomClipper<Rect> {
  _CircleClipper(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  Rect getClip(Size size) => Rect.fromCircle(center: center, radius: radius);

  @override
  bool shouldReclip(_CircleClipper old) =>
      old.center != center || old.radius != radius;
}
