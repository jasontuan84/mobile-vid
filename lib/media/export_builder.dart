/// Turns a [Project] into one FFmpeg command.
///
/// Video: a black canvas of the output size; each visible channel is laid
/// over it from the bottom channel up. Clips joined by transitions become
/// one stream with `xfade`. To keep every clip exactly where the timeline
/// shows it, each side of a transition is padded by half its length with a
/// frozen frame (`tpad`), so the overlap costs no time.
///
/// Audio: every audible clip is cut, sped up, faded, delayed to its start
/// and mixed (`amix`) over a silent bed as long as the project.
library;

import 'dart:math' as math;

import '../domain/chroma_key.dart';
import '../domain/clip_transform.dart';
import '../domain/color_effect.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import '../domain/timeline_ops.dart';
import '../domain/visual_effect.dart';

class ExportPlan {
  const ExportPlan({required this.args, required this.durationUs});

  final List<String> args;
  final int durationUs;
}

/// One loop of an effect clip's particles as numbered PNG files
/// ([pattern] holds `%04d`, numbered from 0), or one picture when [count]
/// is 1.
class OverlayFrames {
  const OverlayFrames({
    required this.pattern,
    required this.count,
    required this.fps,
  });

  final String pattern;
  final int count;
  final int fps;
}

class ExportOptions {
  const ExportOptions({
    required this.resolution,
    required this.videoEncoder,
    required this.outputPath,
    this.coverFrame,
    this.attachedCover,
  });

  final ExportResolution resolution;

  /// FFmpeg encoder name: h264_mediacodec, h264_videotoolbox or libopenh264.
  final String videoEncoder;
  final String outputPath;

  /// A picture of the frame size shown as the first frame instead of the
  /// project's: platforms that take the first frame as the cover show it.
  final String? coverFrame;

  /// A JPEG stored in the MP4 as its cover picture (`attached_pic`).
  final String? attachedCover;
}

ExportPlan buildExport(
  Project project,
  ExportOptions options, {
  required String Function(String media) mediaPath,
  required Map<String, String> textImages,
  Map<String, OverlayFrames> overlays = const {},
}) {
  final total = project.durationUs;
  if (total <= 0) throw ArgumentError('The project is empty');
  final size = project.aspect.frameSize(options.resolution.shortSide);
  final g = _Composite(
    project,
    size.width,
    size.height,
    mediaPath: mediaPath,
    textImages: textImages,
    overlays: overlays,
    // Silent bed, so there is always an audio stream of the full length.
    leading: [
      ['-f', 'lavfi', '-t', _s(total), '-i', 'anullsrc=r=48000:cl=stereo'],
    ],
  );
  const silence = 0;
  final b = g.b;

  var video = g.video;
  final coverFrame = options.coverFrame;
  if (coverFrame != null) {
    // Two frames long, so the picture is surely there when the first frame
    // is drawn; `enable` keeps it to that one frame.
    final k = g.addInput([
      '-loop',
      '1',
      '-framerate',
      '${project.fps}',
      '-t',
      _s(2 * usPerSecond ~/ project.fps),
      '-i',
      coverFrame,
    ]);
    b.add('[$k:v]scale=${size.width}:${size.height},format=rgba', 'cover');
    // By time, not frame number: FFmpeg versions count `n` differently.
    video = b.add(
      '[$video][cover]overlay=eof_action=pass'
      ':enable=\'lt(t,${_s(usPerSecond ~/ (2 * project.fps))})\'',
    );
  }
  b.add('[$video]format=yuv420p', 'vout');

  // Audio.
  final mix = <String>['$silence:a'];
  for (final track in project.tracks) {
    if (!track.kind.hasSound || track.muted) continue;
    for (final c in track.clips) {
      final input = g.inputOf[c.id];
      if (!c.audible || input == null) continue;
      mix.add(b.audioChain(c, input));
    }
  }
  if (mix.length == 1) {
    b.add('[${mix.first}]anull', 'aout');
  } else {
    b.add(
      '${mix.map((l) => '[$l]').join()}amix=inputs=${mix.length}'
          ':duration=first:normalize=0',
      'aout',
    );
  }

  final attached = options.attachedCover;
  final picture = attached == null ? null : g.addInput(['-i', attached]);
  // With a cover picture the MP4 holds two video streams: options for the
  // encoded one name it.
  final v = picture == null ? 'v' : 'v:0';
  final kbps = options.resolution.videoKbps;
  final args = [
    '-y',
    for (final i in g.inputs) ...i,
    '-filter_complex',
    b.graph,
    '-map',
    '[vout]',
    '-map',
    '[aout]',
    if (picture != null) ...[
      '-map',
      '$picture:v',
      '-c:v:1',
      'copy',
      '-disposition:v:1',
      'attached_pic',
    ],
    '-c:$v',
    options.videoEncoder,
    '-b:$v',
    '${kbps}k',
    '-maxrate:$v',
    '${kbps * 3 ~/ 2}k',
    '-bufsize:$v',
    '${kbps * 2}k',
    '-r:$v',
    '${project.fps}',
    '-pix_fmt:$v',
    'yuv420p',
    '-c:a',
    'aac',
    '-b:a',
    '${project.audioBitrateKbps}k',
    '-ar',
    '48000',
    '-t',
    _s(total),
    '-movflags',
    '+faststart',
    options.outputPath,
  ];
  return ExportPlan(args: args, durationUs: total);
}

/// One frame of the project at [atUs], [width]×[height], as the export
/// draws it, written to [outputPath] (PNG or JPEG by its extension).
ExportPlan buildStill(
  Project project, {
  required int atUs,
  required int width,
  required int height,
  required String outputPath,
  required String Function(String media) mediaPath,
  required Map<String, String> textImages,
  Map<String, OverlayFrames> overlays = const {},
}) {
  final total = project.durationUs;
  if (total <= 0) throw ArgumentError('The project is empty');
  final frameUs = usPerSecond ~/ project.fps;
  final at = atUs.clamp(0, math.max(0, total - frameUs)).toInt();
  final g = _Composite(
    project,
    width,
    height,
    mediaPath: mediaPath,
    textImages: textImages,
    overlays: overlays,
  );
  g.b.add('[${g.video}]null', 'vout');
  return ExportPlan(
    args: [
      '-y',
      for (final i in g.inputs) ...i,
      '-filter_complex',
      g.b.graph,
      '-map',
      '[vout]',
      '-ss',
      _s(at),
      '-frames:v',
      '1',
      '-update',
      '1',
      if (!outputPath.toLowerCase().endsWith('.png')) ...['-q:v', '2'],
      outputPath,
    ],
    durationUs: 0,
  );
}

/// The inputs and the filter graph that draw a project's picture: a
/// black canvas and every visible channel over it, bottom channel first.
/// [video] is the label of the result.
class _Composite {
  _Composite(
    Project project,
    int w,
    int h, {
    required String Function(String media) mediaPath,
    required Map<String, String> textImages,
    Map<String, OverlayFrames> overlays = const {},
    List<List<String>> leading = const [],
  }) : b = _GraphBuilder(project, w, h) {
    inputs.addAll(leading);
    final total = project.durationUs;

    // One input per clip that needs a file.
    for (final track in project.tracks) {
      for (final c in track.clips) {
        switch (c.kind) {
          case ClipKind.video:
          case ClipKind.audio:
            inputOf[c.id] = addInput([
              '-ss',
              _s(c.sourceInUs),
              '-t',
              _s(c.sourceSpanUs),
              '-i',
              mediaPath(c.media!),
            ]);
          case ClipKind.image:
            inputOf[c.id] = addInput([
              '-loop',
              '1',
              '-framerate',
              '${project.fps}',
              '-t',
              _s(c.durationUs),
              '-i',
              mediaPath(c.media!),
            ]);
          case ClipKind.text:
            final png = textImages[c.id];
            if (png != null) {
              inputOf[c.id] = addInput([
                '-loop',
                '1',
                '-framerate',
                '${project.fps}',
                '-t',
                _s(c.durationUs),
                '-i',
                png,
              ]);
            }
          case ClipKind.effect:
            // Pixel steps are filters; particles come drawn, as one loop
            // of pictures repeated, or one picture for a still.
            final frames = overlays[c.id];
            if (frames != null) {
              inputOf[c.id] = addInput([
                '-framerate',
                '${frames.fps}',
                if (frames.count > 1) ...[
                  '-stream_loop',
                  '-1',
                  '-start_number',
                  '0',
                ] else ...[
                  '-loop',
                  '1',
                ],
                '-t',
                _s(c.durationUs),
                '-i',
                frames.pattern,
              ]);
            }
        }
      }
    }

    b.add(
      'color=c=black:s=${w}x$h:r=${project.fps}:d=${_s(total)},format=yuv420p',
      'base',
    );
    var current = 'base';
    final visual = project.tracks.reversed
        .where((t) => t.kind.isVisual && !t.hidden && t.clips.isNotEmpty)
        .toList();
    final baseTrack = visual
        .where((t) => t.kind != ClipKind.text && t.kind.drawsPicture)
        .firstOrNull;
    for (final track in visual) {
      if (track.kind == ClipKind.effect) {
        // Over everything drawn so far, that is every channel below.
        current = b.effectTrack(current, [
          for (final c in track.clips)
            if (c.visualEffect case final effect? when c.effectIntensity > 0)
              (
                startUs: c.startUs,
                endUs: c.endUs,
                spec: effect.spec.at(c.effectIntensity.clamp(0.0, 1.0)),
                overlayInput: inputOf[c.id],
              ),
        ], totalUs: total);
        continue;
      }
      final isBase = identical(track, baseTrack);
      for (final group in _transitionGroups(track)) {
        final chain = b.chainGroup(group, inputOf, isBase: isBase);
        if (chain == null) continue;
        final start = group.first.startUs, end = group.last.endUs;
        final positioned = b.add('[$chain]setpts=PTS-STARTPTS+${_s(start)}/TB');
        current = b.add(
          '[$current][$positioned]overlay=eof_action=pass'
          ':enable=\'between(t,${_s(start)},${_s(end)})\'',
        );
      }
    }
    video = current;
  }

  final _GraphBuilder b;
  final inputs = <List<String>>[];
  final inputOf = <String, int>{};
  late final String video;

  int addInput(List<String> args) {
    inputs.add(args);
    return inputs.length - 1;
  }
}

/// Splits a channel into runs of clips joined by transitions.
List<List<Clip>> _transitionGroups(Track track) {
  final groups = <List<Clip>>[];
  for (final c in track.clips) {
    final prev = groups.lastOrNull?.last;
    final joined =
        prev?.transitionOut != null &&
        (c.startUs - prev!.endUs).abs() <= adjacencyToleranceUs;
    if (joined) {
      groups.last.add(c);
    } else {
      groups.add([c]);
    }
  }
  return groups;
}

/// Seconds with millisecond precision, as FFmpeg options take them.
String _s(int us) => (us / usPerSecond).toStringAsFixed(3);

class _GraphBuilder {
  _GraphBuilder(this.project, this.w, this.h);

  final Project project;
  final int w;
  final int h;
  final _parts = <String>[];
  var _n = 0;

  String get graph => _parts.join(';');

  /// Adds `filter` with an output label (a new one unless given) and
  /// returns that label.
  String add(String filter, [String? label]) {
    final out = label ?? 'l${_n++}';
    _parts.add('$filter[$out]');
    return out;
  }

  /// Processes each clip of a group and joins them with xfade. Returns the
  /// group's output label, or null if no clip has an input.
  String? chainGroup(
    List<Clip> group,
    Map<String, int> inputOf, {
    required bool isBase,
  }) {
    String? acc;
    var accLen = 0;
    for (var i = 0; i < group.length; i++) {
      final c = group[i];
      final input = inputOf[c.id];
      if (input == null) continue;
      final inPad = i > 0 ? group[i - 1].transitionOut!.durationUs ~/ 2 : 0;
      final outPad = i < group.length - 1
          ? c.transitionOut!.durationUs ~/ 2
          : 0;
      final stream = _clip(
        c,
        input,
        isBase: isBase,
        inPad: inPad,
        outPad: outPad,
      );
      final len = c.durationUs + inPad + outPad;
      if (acc == null) {
        acc = stream;
        accLen = len;
      } else {
        final tr = group[i - 1].transitionOut!;
        final offset = accLen - tr.durationUs;
        acc = add(
          '[$acc][$stream]xfade=transition=${tr.type.xfade}'
          ':duration=${_s(tr.durationUs)}:offset=${_s(offset)}',
        );
        accLen += len - tr.durationUs;
      }
    }
    return acc;
  }

  String _clip(
    Clip c,
    int input, {
    required bool isBase,
    required int inPad,
    required int outPad,
  }) {
    final steps = <String>[
      c.kind == ClipKind.video && c.speed != 1
          ? 'setpts=(PTS-STARTPTS)/${c.speed}'
          : 'setpts=PTS-STARTPTS',
      'fps=${project.fps}',
      // Key on the clip's own pixels, before it is placed or graded.
      if (c.chromaKey != null) ...chromaKeyFilters(c.chromaKey!),
    ];
    final String placed;
    if (c.kind == ClipKind.text) {
      steps.addAll(['scale=$w:$h', 'format=yuva420p']);
      placed = add('[$input:v]${steps.join(',')}');
    } else if (!c.transform.isIdentity || c.chromaKey != null) {
      placed = _transformedClip(c, '[$input:v]${steps.join(',')}', isBase);
    } else if (!isBase) {
      steps.addAll([
        'scale=$w:$h:force_original_aspect_ratio=decrease',
        'format=rgba',
        'pad=$w:$h:(ow-iw)/2:(oh-ih)/2:color=black@0',
      ]);
      placed = add('[$input:v]${steps.join(',')}');
    } else {
      placed = _fitToFrame('[$input:v]${steps.join(',')}');
    }
    final finish = <String>[
      ?_effect(c),
      isBase ? 'format=yuv420p' : 'format=yuva420p',
      'trim=duration=${_s(c.durationUs)}',
      'setpts=PTS-STARTPTS',
      if (inPad > 0 || outPad > 0)
        'tpad=start_mode=clone:start_duration=${_s(inPad)}'
            ':stop_mode=clone:stop_duration=${_s(outPad)}',
      'settb=AVTB',
    ];
    return add('[$placed]${finish.join(',')}');
  }

  /// Places media on the bottom channel by the project's fit mode.
  String _fitToFrame(String source) {
    switch (project.fitMode) {
      case FitMode.fit:
        return add(
          '$source,scale=$w:$h:force_original_aspect_ratio=decrease'
          ',pad=$w:$h:(ow-iw)/2:(oh-ih)/2:color=black',
        );
      case FitMode.fill:
        return add(
          '$source,scale=$w:$h:force_original_aspect_ratio=increase,crop=$w:$h',
        );
      case FitMode.blur:
        final split = 'l${_n++}', fgIn = 'l${_n++}';
        _parts.add('$source,split=2[$split][$fgIn]');
        // Blur a small copy: far cheaper than blurring at full size.
        final sw = _even(w / 8), sh = _even(h / 8);
        final bg = add(
          '[$split]scale=$sw:$sh:force_original_aspect_ratio=increase'
          ',crop=$sw:$sh,gblur=sigma=8,scale=$w:$h',
        );
        final fg = add(
          '[$fgIn]scale=$w:$h:force_original_aspect_ratio=decrease',
        );
        return add('[$bg][$fg]overlay=(W-w)/2:(H-h)/2');
    }
  }

  static int _even(double v) => math.max(2, (v / 2).round() * 2);

  /// A full frame stream of one color, endless; overlay cuts it short.
  String _canvas(String color) =>
      add('color=c=$color:s=${w}x$h:r=${project.fps},format=rgba');

  /// A moved, stretched, turned or flipped clip on a full frame: clear on
  /// upper channels, black or the blurred picture on the bottom one.
  String _transformedClip(Clip c, String source, bool isBase) {
    final aspect = mediaAspectOf(c.mediaWidth, c.mediaHeight);
    final cover = isBase && project.fitMode == FitMode.fill;
    final home = homeSize(aspect, w.toDouble(), h.toDouble(), cover: cover);
    // A keyed bottom clip shows black through its cleared parts, so it
    // gets no blurred copy of itself behind.
    if (!isBase || project.fitMode != FitMode.blur || c.chromaKey != null) {
      final color = isBase ? 'black' : 'black@0';
      return _placeTransformed(source, home, c.transform, _canvas(color));
    }
    final split = 'l${_n++}', fgIn = 'l${_n++}';
    _parts.add('$source,split=2[$split][$fgIn]');
    final sw = _even(w / 8), sh = _even(h / 8);
    final bg = add(
      '[$split]scale=$sw:$sh:force_original_aspect_ratio=increase'
      ',crop=$sw:$sh,gblur=sigma=8,scale=$w:$h,format=rgba',
    );
    return _placeTransformed('[$fgIn]null', home, c.transform, bg);
  }

  /// Scales [source] to its box, flips and turns it, then lays it on
  /// [canvas] with the box center where the transform puts it. Matches the
  /// preview: flip first, then turn clockwise around the center.
  String _placeTransformed(
    String source,
    BoxSize home,
    ClipTransform t,
    String canvas,
  ) {
    final a = t.radians.toStringAsFixed(6);
    final steps = [
      'format=rgba',
      'scale=${math.max(2, (home.w * t.scaleX).round())}'
          ':${math.max(2, (home.h * t.scaleY).round())}',
      if (t.flipX) 'hflip',
      if (t.flipY) 'vflip',
      if (t.rotation != 0) 'rotate=$a:ow=rotw($a):oh=roth($a):c=none',
    ];
    final picture = add('$source,${steps.join(',')}');
    final cx = (t.x * w).toStringAsFixed(2), cy = (t.y * h).toStringAsFixed(2);
    return add(
      '[$canvas][$picture]overlay=x=$cx-overlay_w/2:y=$cy-overlay_h/2'
      ':shortest=1:format=auto',
    );
  }

  /// The clip's color effect as FFmpeg filters.
  static String? _effect(Clip c) {
    if (c.effect == ColorEffect.none || c.effectIntensity <= 0) return null;
    return _matrixFilters(c.effect.matrixAt(c.effectIntensity));
  }

  /// [matrix] as one colorchannelmixer on opaque RGBA: the offsets ride on
  /// the alpha column (alpha is 255), so the sum is clipped once, at the
  /// end, as ColorFilter.matrix does. Clipping before adding the offsets
  /// would flatten highlights.
  static String _matrixFilters(ColorMatrix matrix) {
    final m = matrix.values;
    String f(double v) => v.toStringAsFixed(5);
    const ch = ['r', 'g', 'b'];
    final largest = [
      for (var row = 0; row < 3; row++)
        for (var col = 0; col < 4; col++) m[row * 5 + col].abs(),
    ].reduce(math.max);
    // colorchannelmixer takes -2 to 2. Past that, mix at half scale in 16
    // bits, where nothing that matters clips, then double.
    final half = largest > 2;
    final k = half ? 0.5 : 1.0;
    final options = [
      for (var row = 0; row < 3; row++) ...[
        for (var col = 0; col < 3; col++)
          '${ch[row]}${ch[col]}=${f(m[row * 5 + col] * k)}',
        '${ch[row]}a=${f((m[row * 5 + 3] + m[row * 5 + 4] / 255) * k)}',
      ],
    ];
    if (!half) {
      return 'format=rgba,colorchannelmixer=${options.join(':')}';
    }
    return 'format=rgba64,colorchannelmixer=${options.join(':')}'
        ',colorchannelmixer=rr=2:gg=2:bb=2,format=rgba';
  }

  /// [source] (the timeline from 0 to [totalUs]) with [effects] applied,
  /// each while it lasts; they must not overlap.
  ///
  /// The timeline is cut once into whole frames, a piece per effect and per
  /// gap, and joined again. Laying each effect over a copy of everything
  /// instead costs twice as much with every effect clip.
  String effectTrack(
    String source,
    List<({int startUs, int endUs, EffectSpec spec, int? overlayInput})>
    effects, {
    required int totalUs,
  }) {
    int frame(int us) => (us * project.fps / usPerSecond).round();
    final total = frame(totalUs);
    final pieces = <(int, int, int?)>[]; // start frame, end frame, effect
    var at = 0;
    final sorted = [...effects]..sort((a, b) => a.startUs - b.startUs);
    for (final (i, e) in sorted.indexed) {
      final a = math.max(at, frame(e.startUs));
      final z = math.min(total, frame(e.endUs));
      if (z <= a) continue;
      if (a > at) pieces.add((at, a, null));
      pieces.add((a, z, i));
      at = z;
    }
    if (pieces.isEmpty) return source;
    if (at < total) pieces.add((at, total, null));

    final cuts = [for (var i = 0; i < pieces.length; i++) 'l${_n++}'];
    _parts.add(
      pieces.length == 1
          ? '[$source]null[${cuts.single}]'
          : '[$source]split=${pieces.length}${cuts.map((c) => '[$c]').join()}',
    );
    final joined = <String>[];
    for (final (i, (a, z, effect)) in pieces.indexed) {
      // Trimmed, the piece keeps the timeline's times, which the effect's
      // expressions use; concat wants each to start at 0.
      var piece = add('[${cuts[i]}]trim=start_frame=$a:end_frame=$z');
      if (effect != null) {
        final e = sorted[effect];
        piece = effectSpec(
          piece,
          e.spec,
          e.startUs,
          overlayInput: e.overlayInput,
        );
      }
      joined.add(add('[$piece]setsar=1,setpts=PTS-STARTPTS'));
    }
    if (joined.length == 1) return joined.single;
    return add('${joined.map((j) => '[$j]').join()}concat=n=${joined.length}');
  }

  /// [source], cut to an effect's time (timestamps from the timeline), put
  /// through every step of [e] in the order of
  /// lib/domain/visual_effect.dart; [startUs] is when the effect starts.
  String effectSpec(
    String source,
    EffectSpec e,
    int startUs, {
    int? overlayInput,
  }) {
    final start = _s(startUs);
    // Seconds into the effect; trim keeps the timeline's timestamps.
    final T = '(t-$start)';
    String f(num v) => v.toStringAsFixed(5);
    String frac(String v) => '($v-floor($v))';
    var cur = source;
    void step(String filters) => cur = add('[$cur]$filters');

    if (e.blur * w > 0.05) step('gblur=sigma=${f(e.blur * w)}');

    if (e.shake != Shake.none && e.shakeAmount > 0) {
      final z = 1 + 2 * e.shakeAmount;
      final String sx, sy;
      final hz = f(e.shakeHz);
      if (e.shake == Shake.smooth) {
        sx = '0.6*sin(2*PI*$hz*$T)+0.4*sin(2*PI*1.7*$hz*$T+1.3)';
        sy = '0.6*sin(2*PI*1.3*$hz*$T+0.7)+0.4*sin(2*PI*2.1*$hz*$T+2.1)';
      } else {
        final n = 'floor($hz*$T)';
        final moved = 'lt(${frac('$n*$chanceStep')},$jitterChance)';
        sx = '$moved*(2*${frac('$n*$placeStep')}-1)';
        sy = '$moved*(${frac('$n*$jitterYStep')}-0.5)';
      }
      step(
        'scale=${_even(w * z)}:${_even(h * z)},crop=$w:$h'
        ":x='(iw-ow)/2+${f(e.shakeAmount * w)}*($sx)'"
        ":y='(ih-oh)/2+${f(e.shakeAmount * h)}*($sy)'",
      );
    }

    // The right (or bottom) half shows the other one, flipped.
    void reflect({required bool across}) {
      final a = 'l${_n++}', b = 'l${_n++}';
      _parts.add('[$cur]split[$a][$b]');
      final half = add(
        across ? '[$b]crop=iw/2:ih:0:0,hflip' : '[$b]crop=iw:ih/2:0:0,vflip',
      );
      cur = add('[$a][$half]overlay=${across ? 'W/2:0' : '0:H/2'}');
    }

    if (e.mirror == Mirror.horizontal || e.mirror == Mirror.quad) {
      reflect(across: true);
    }
    if (e.mirror == Mirror.vertical || e.mirror == Mirror.quad) {
      reflect(across: false);
    }

    final block = (e.pixel * w).round();
    // In RGB: on 4:2:0, color is averaged over blocks offset from luma's.
    if (block >= 2) step('format=gbrp,pixelize=w=$block:h=$block');

    final split = (e.rgbSplit * w).round();
    if (split >= 1) step('rgbashift=rh=$split:bh=${-split}');

    final color = e.color;
    if (color != null) step(_matrixFilters(color));

    final levels = e.posterize;
    if (levels > 1) {
      final lut = "'floor(val*$levels/256)*255/${levels - 1}'";
      step('lutrgb=r=$lut:g=$lut:b=$lut');
    }

    final bright = [
      if (e.flicker > 0)
        '${f(e.flicker)}*($flickerW1*sin(2*PI*$flickerHz1*$T)'
            '+$flickerW2*sin(2*PI*$flickerHz2*$T))',
      if (e.strobe > 0 && e.strobeHz > 0)
        '${f(e.strobe)}*lt(${frac('$T*${f(e.strobeHz)}')},$strobeDuty)',
    ];
    final hue = [
      if (e.hueSpin > 0) "h='${f(360 * e.hueSpin)}*$T'",
      // hue's b adds 25.5 × b to 8-bit luma, which spans 219 steps.
      if (bright.isNotEmpty)
        "b='${f(255 / 25.5 * 219 / 255)}*(${bright.join('+')})'",
    ];
    // Not eq for brightness: that one is GPL, so the app's FFmpeg lacks it.
    if (hue.isNotEmpty) step('hue=${hue.join(':')}');

    if (e.grain > 0) step('noise=c0s=${e.grain}:c0f=t');
    // In RGB: on YUV, vignette scales limited range luma, darker than the
    // preview's scaling of RGB.
    if (e.vignette > 0) step('format=gbrp,vignette=angle=${f(e.vignette)}');

    if (e.scanlines > 0 && e.scanlineDark > 0) {
      // A multiple of 4, as in the shader.
      final spacing = 4 * math.max(1, (e.scanlines * h / 4).round());
      final thick = spacing ~/ 2;
      // drawgrid also draws a column at x = 0: draw it in padding and cut
      // that off. In packed RGB: on 4:2:0 the lines' chroma darkens the
      // rows between them, and on gbrp they come out darker once turned
      // back to YUV.
      step(
        'format=rgb24,pad=iw+$thick:ih:$thick:0,drawgrid=w=iw:h=$spacing:t=$thick'
        ':c=black@${f(e.scanlineDark)},crop=iw-$thick:ih:$thick:0',
      );
    }

    if (e.scratch > 0) {
      final n = 'floor($T*$scratchHz)';
      final lineW = math.max(2, (w / 360).round());
      final line = add(
        'color=c=white@${f(e.scratch)}:s=${lineW}x$h:r=${project.fps}'
        ',format=rgba',
      );
      cur = add(
        '[$cur][$line]overlay=shortest=1:eval=frame'
        ":x='W*${frac('$n*$placeStep')}':y=0"
        ":enable='lt(${frac('$n*$chanceStep')},$scratchChance)'",
      );
    }

    if (overlayInput != null) {
      final particles = add(
        '[$overlayInput:v]scale=$w:$h,format=rgba'
        ',setpts=PTS-STARTPTS+$start/TB',
      );
      cur = add('[$cur][$particles]overlay=eof_action=pass:format=auto');
    }
    return cur;
  }

  /// Cuts, speeds, levels, fades and delays one clip's sound.
  String audioChain(Clip c, int input) {
    final steps = <String>[
      'aformat=sample_rates=48000:channel_layouts=stereo',
      'asetpts=PTS-STARTPTS',
      ..._atempo(c.speed),
      'atrim=duration=${_s(c.durationUs)}',
      if (c.volume != 1) 'volume=${c.volume.toStringAsFixed(3)}',
      if (c.fadeInUs > 0) 'afade=t=in:st=0:d=${_s(c.fadeInUs)}',
      if (c.fadeOutUs > 0)
        'afade=t=out:st=${_s(c.durationUs - c.fadeOutUs)}:d=${_s(c.fadeOutUs)}',
      'adelay=${c.startUs ~/ 1000}:all=1',
    ];
    return add('[$input:a]${steps.join(',')}');
  }

  /// atempo takes 0.5–2 per step, so larger changes chain several.
  static List<String> _atempo(double speed) {
    if (speed == 1) return const [];
    final steps = <String>[];
    var s = speed;
    while (s > 2) {
      steps.add('atempo=2');
      s /= 2;
    }
    while (s < 0.5) {
      steps.add('atempo=0.5');
      s /= 0.5;
    }
    steps.add('atempo=${s.toStringAsFixed(4)}');
    return steps;
  }
}

/// A graph that applies [spec] to input 0 (a [w]×[h] picture at [fps])
/// from [startUs] to [endUs]; its result is labelled `out`. For tests.
String effectGraph(
  EffectSpec spec, {
  required int w,
  required int h,
  required int fps,
  required int startUs,
  required int endUs,
}) {
  final b = _GraphBuilder(
    Project(
      id: 'fx',
      name: 'fx',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      fps: fps,
    ),
    w,
    h,
  );
  final result = b.effectTrack('0:v', [
    (startUs: startUs, endUs: endUs, spec: spec, overlayInput: null),
  ], totalUs: endUs);
  b.add('[$result]null', 'out');
  return b.graph;
}

/// A clip's color effect as FFmpeg filters, or null without one.
String? clipEffectFilter(Clip c) => _GraphBuilder._effect(c);

/// FFmpeg atempo steps for [speed].
List<String> atempoFilters(double speed) => _GraphBuilder._atempo(speed);
