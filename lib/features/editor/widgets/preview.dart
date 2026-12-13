import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../domain/clip_transform.dart';
import '../../../domain/color_effect.dart';
import '../../../domain/presets.dart';
import '../../../domain/project.dart';
import '../../../domain/visual_effect.dart';
import '../../../media/effect_painters.dart';
import '../../../media/text_painter.dart';
import '../chroma_shader.dart';
import '../effect_shader.dart';
import '../transition_shader.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';

/// The video frame at the playhead, in the project's aspect ratio.
class Preview extends StatelessWidget {
  const Preview({
    super.key,
    required this.editor,
    required this.engine,
    this.compareOriginal = false,
    this.maskOf,
  }) : ghostOf = null;

  /// Only clip [ghostOf], faint and not cut at the frame edge, to show
  /// what lies outside the frame while it is being transformed.
  const Preview.ghost({
    super.key,
    required this.editor,
    required this.engine,
    required String this.ghostOf,
  }) : compareOriginal = false,
       maskOf = null;

  final EditorController editor;
  final PreviewEngine engine;

  /// Draws clips without color effects, for "hold to compare".
  final bool compareOriginal;
  final String? ghostOf;

  /// Shows this clip's chroma key matte instead of its picture.
  final String? maskOf;

  @override
  Widget build(BuildContext context) {
    final project = editor.project;
    final ghost = ghostOf;
    if (ghost != null) {
      return Center(
        child: AspectRatio(
          aspectRatio: project.aspect.ratio,
          child: LayoutBuilder(
            builder: (context, box) => ListenableBuilder(
              listenable: Listenable.merge([engine, engine.position]),
              builder: (context, _) {
                final found = project.find(ghost);
                if (found == null ||
                    !found.clip.containsUs(engine.position.value)) {
                  return const SizedBox.shrink();
                }
                final isBase = identical(found.track, baseTrackOf(project));
                return Opacity(
                  opacity: 0.3,
                  child: _keyed(
                    found.clip,
                    _media(
                      project,
                      found.clip,
                      box.biggest,
                      isBase,
                      withBackdrop: false,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }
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

  /// Width over height of a photo or video clip, as the preview and
  /// export size it.
  static double aspectOf(Clip c, PreviewEngine engine) {
    if (c.mediaWidth != null) {
      return mediaAspectOf(c.mediaWidth, c.mediaHeight);
    }
    final ctrl = c.kind == ClipKind.video ? engine.videoOf(c.id) : null;
    final a = ctrl?.value.aspectRatio ?? 0;
    return a > 0 ? a : 1;
  }

  /// The lowest visible picture channel, which fills the frame.
  static Track? baseTrackOf(Project project) => project.tracks.reversed
      .where(
        (tr) => tr.kind.drawsPicture && !tr.hidden && tr.kind != ClipKind.text,
      )
      .firstOrNull;

  List<Widget> _layers(Project project, int t, Size frame) {
    final visual = project.tracks.reversed
        .where((tr) => tr.kind.isVisual && !tr.hidden)
        .toList();
    final base = baseTrackOf(project);
    final out = <Widget>[];
    for (final track in visual) {
      if (track.kind == ClipKind.effect) {
        final c = track.clipAt(t);
        final effect = c?.visualEffect;
        if (c == null || effect == null || compareOriginal) continue;
        final k = c.effectIntensity.clamp(0.0, 1.0);
        if (k <= 0) continue;
        final spec = effect.spec.at(k);
        final seconds = (t - c.startUs) / usPerSecond;
        final filter = VisualEffectShaders.filterFor(
          spec,
          seconds,
          frame.width,
        );
        // Over everything drawn so far, black included, as the export
        // draws it over its black canvas.
        Widget below = Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            ...out,
          ],
        );
        if (filter != null) {
          below = ImageFiltered(imageFilter: filter, child: below);
        }
        out
          ..clear()
          ..add(below);
        if (spec.overlay != EffectOverlay.none) {
          out.add(
            CustomPaint(
              size: frame,
              painter: _OverlayPainter(spec.overlay, seconds, k),
            ),
          );
        }
        continue;
      }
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
    // Key first, on the clip's own colors; then grade.
    Widget placed = _keyed(
      c,
      SizedBox.fromSize(size: frame, child: _media(project, c, frame, isBase)),
    );
    final mask = maskOf == c.id && c.chromaKey != null;
    if (mask) {
      // The matte on black, covering the channels below edge to edge.
      return ColoredBox(color: Colors.black, child: placed);
    }
    if (!compareOriginal && !mask && c.effect != ColorEffect.none) {
      placed = ColorFiltered(
        colorFilter: ColorFilter.matrix(
          c.effect.matrixAt(c.effectIntensity).values,
        ),
        child: placed,
      );
    }
    return SizedBox.fromSize(size: frame, child: placed);
  }

  /// [child] with [c]'s backdrop color cleared, when it has a key and the
  /// shader is ready.
  Widget _keyed(Clip c, Widget child) {
    final key = c.chromaKey;
    if (key == null || compareOriginal) return child;
    final filter = ChromaKeyShader.filterFor(key, mask: maskOf == c.id);
    if (filter == null) return child;
    return ImageFiltered(imageFilter: filter, child: child);
  }

  /// A photo or video clip placed in the frame by its transform. The
  /// bottom channel in blur mode also gets the blurred picture behind,
  /// unless [withBackdrop] is off.
  Widget _media(
    Project project,
    Clip c,
    Size frame,
    bool isBase, {
    bool withBackdrop = true,
  }) {
    final Widget media;
    final aspect = aspectOf(c, engine);
    if (c.kind == ClipKind.video) {
      final ctrl = engine.videoOf(c.id);
      if (ctrl == null) return const SizedBox.shrink();
      media = SizedBox(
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
    final cover = isBase && project.fitMode == FitMode.fill;
    final picture = TransformedMedia(
      transform: c.transform,
      home: homeSize(aspect, frame.width, frame.height, cover: cover),
      frame: frame,
      child: media,
    );
    // A keyed bottom clip shows black through, like the export.
    if (!isBase ||
        project.fitMode != FitMode.blur ||
        !withBackdrop ||
        c.chromaKey != null) {
      return picture;
    }
    return Stack(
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
        picture,
      ],
    );
  }
}

/// [child] stretched over its box and placed by [transform]: flipped, then
/// turned clockwise around the box center. Same as the export.
class TransformedMedia extends StatelessWidget {
  const TransformedMedia({
    super.key,
    required this.transform,
    required this.home,
    required this.frame,
    required this.child,
  });

  final ClipTransform transform;
  final BoxSize home;
  final Size frame;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = transform;
    final w = home.w * t.scaleX, h = home.h * t.scaleY;
    return Stack(
      clipBehavior: ui.Clip.none,
      children: [
        Positioned(
          left: t.x * frame.width - w / 2,
          top: t.y * frame.height - h / 2,
          width: w,
          height: h,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationZ(t.radians)
              ..multiply(
                Matrix4.diagonal3Values(t.flipX ? -1 : 1, t.flipY ? -1 : 1, 1),
              ),
            child: FittedBox(fit: BoxFit.fill, child: child),
          ),
        ),
      ],
    );
  }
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
        if (TransitionMask.id(type) != null) {
          // Outgoing over incoming, kept where the mask says.
          final mask = TransitionMask.shader(type, p, Size(w, h));
          if (mask != null) {
            return Stack(
              fit: StackFit.expand,
              children: [
                to,
                ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (_) => mask,
                  child: from,
                ),
              ],
            );
          }
        }
        // xfade's progress runs from 1 down to 0.
        final q = 1 - p;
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
            // Until the mask shader loads.
            TransitionType.circle ||
            TransitionType.circleClose ||
            TransitionType.radial => [
              from,
              ClipOval(
                clipper: _CircleClipper(
                  Offset(w / 2, h / 2),
                  p * math.sqrt(w * w + h * h) / 2,
                ),
                child: to,
              ),
            ],
            TransitionType.wipeRight ||
            TransitionType.smoothRight ||
            TransitionType.slices => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(0, 0, w * p, h)),
                child: to,
              ),
            ],
            TransitionType.wipeUp ||
            TransitionType.smoothUp ||
            TransitionType.bars => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(0, h * q, w, h * p)),
                child: to,
              ),
            ],
            TransitionType.wipeDown ||
            TransitionType.smoothDown ||
            TransitionType.diagonal => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(0, 0, w, h * p)),
                child: to,
              ),
            ],
            TransitionType.smoothLeft => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(w * q, 0, w * p, h)),
                child: to,
              ),
            ],
            TransitionType.openHorizontal => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(0, h * q / 2, w, h * p)),
                child: to,
              ),
            ],
            TransitionType.openVertical => [
              from,
              ClipRect(
                clipper: _RectClipper(Rect.fromLTWH(w * q / 2, 0, w * p, h)),
                child: to,
              ),
            ],
            TransitionType.slideDown => [
              Transform.translate(offset: Offset(0, p * h), child: from),
              Transform.translate(offset: Offset(0, -q * h), child: to),
            ],
            // On black: the outgoing clip shrinks to the center, then the
            // incoming one grows from it.
            TransitionType.rectCrop => [
              const ColoredBox(color: Colors.black),
              ClipRect(
                clipper: _RectClipper(
                  Rect.fromCenter(
                    center: Offset(w / 2, h / 2),
                    width: 2 * ((2 * q - 1).abs() * w / 2).floorToDouble(),
                    height: 2 * ((2 * q - 1).abs() * h / 2).floorToDouble(),
                  ),
                ),
                child: q < 0.5 ? to : from,
              ),
            ],
            TransitionType.circleCrop => [
              const ColoredBox(color: Colors.black),
              ClipOval(
                clipper: _CircleClipper(
                  Offset(w / 2, h / 2),
                  math.pow((2 * q - 1).abs(), 3) * math.sqrt(w * w + h * h) / 2,
                ),
                child: q < 0.5 ? to : from,
              ),
            ],
            TransitionType.squeezeH => [
              to,
              Transform.scale(scaleY: math.max(q, 0.0001), child: from),
            ],
            TransitionType.squeezeV => [
              to,
              Transform.scale(scaleX: math.max(q, 0.0001), child: from),
            ],
            TransitionType.fadeGrays => _fadeGrays(q),
          },
        );
      },
    );
  }

  /// xfade's fadegrays at its progress [q]: each clip passes through its
  /// own gray (luma) while they cross.
  List<Widget> _fadeGrays(double q) {
    double ss(double e0, double e1, double x) {
      final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }

    // Full color at [keep], gray at 0.
    List<double> toward(double keep) {
      const lr = 0.299, lg = 0.587, lb = 0.114;
      final g = 1 - keep;
      return [
        keep + g * lr, g * lg, g * lb, 0, 0, //
        g * lr, keep + g * lg, g * lb, 0, 0,
        g * lr, g * lg, keep + g * lb, 0, 0,
        0, 0, 0, 1, 0,
      ];
    }

    return [
      ColorFiltered(
        colorFilter: ColorFilter.matrix(toward(1 - ss(0.2, 1, q))),
        child: to,
      ),
      Opacity(
        opacity: q.clamp(0, 1),
        child: ColorFiltered(
          colorFilter: ColorFilter.matrix(toward(ss(0.8, 1, q))),
          child: from,
        ),
      ),
    ];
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

/// An effect's particles at [seconds] into the effect.
class _OverlayPainter extends CustomPainter {
  const _OverlayPainter(this.overlay, this.seconds, this.k);

  final EffectOverlay overlay;
  final double seconds;
  final double k;

  @override
  void paint(Canvas canvas, Size size) =>
      paintOverlay(canvas, size, overlay, seconds, k);

  @override
  bool shouldRepaint(_OverlayPainter old) =>
      old.overlay != overlay || old.seconds != seconds || old.k != k;
}
