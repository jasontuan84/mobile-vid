import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/cover.dart';
import '../../../domain/project.dart';
import '../../../domain/timeline_ops.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../media/media_service.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';
import '../timeline_zoom.dart';
import 'format.dart';
import 'visual_effect_sheet.dart';

// Channel label: a 4 dp color strip, two 32 dp cells (eye or speaker, and
// speaker or kind icon) and the 24 dp up/down column. Each button keeps a
// touch area of at least 32 dp wide by the row height (36 dp and up).
const _cellWidth = 32.0;
const _moveWidth = 24.0;
const _headerWidth = 4 + _cellWidth * 2 + _moveWidth;
const _rulerHeight = 32.0;

/// The cover channel: the first row, above every channel.
const _coverHeight = 48.0;
const _rowGap = 6.0;
const _handleWidth = 14.0;

/// Height of the add channel button under the last channel.
const _addHeight = 40.0;

/// Snap distance on screen, whatever the zoom.
const _snapPixels = 12.0;

double rowHeight(ClipKind kind) => switch (kind) {
  ClipKind.video => 56,
  ClipKind.image => 44,
  ClipKind.audio => 44,
  ClipKind.text => 36,
  ClipKind.effect => 36,
};

Color clipColor(ClipKind kind) => switch (kind) {
  ClipKind.video => Brand.videoClip,
  ClipKind.image => Brand.imageClip,
  ClipKind.audio => Brand.audioClip,
  ClipKind.text => Brand.textClip,
  ClipKind.effect => Brand.effectClip,
};

Color kindAccent(ClipKind kind) => switch (kind) {
  ClipKind.video => Brand.coral,
  ClipKind.image => Brand.yellow,
  ClipKind.audio => Brand.teal,
  ClipKind.text => Brand.lavender,
  ClipKind.effect => Brand.sky,
};

/// Channels and their clips, scrolled under a playhead fixed at the
/// center of the content area.
class Timeline extends StatefulWidget {
  const Timeline({
    super.key,
    required this.editor,
    required this.engine,
    required this.onTransitionTap,
    required this.onTrackMenu,
    required this.onAddChannel,
    required this.onCoverTap,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final void Function(String leftClipId) onTransitionTap;
  final void Function(Track track) onTrackMenu;
  final VoidCallback onAddChannel;

  /// Opens the cover editor.
  final VoidCallback onCoverTap;

  @override
  State<Timeline> createState() => _TimelineState();
}

enum _Mode { none, scroll, zoom, trimStart, trimEnd, move }

class _TimelineState extends State<Timeline> with TickerProviderStateMixin {
  late final AnimationController _fling = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => widget.engine.seek(_fling.value.round()));

  /// Zoom buttons ease between levels, evenly on a log scale.
  late final AnimationController _zoomAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_onZoomTick);
  double _zoomFrom = defaultPps;
  double _zoomTo = defaultPps;

  /// Zoom before "fit", for the fit button to go back to.
  double? _beforeFit;

  /// Shows the ruler scale briefly while zooming.
  var _showScale = false;
  Timer? _scaleTimer;

  // For haptic ticks at the zoom limits and when passing "fit".
  var _atLimit = false;
  double? _lastFitSide;
  DateTime? _lastRulerTap;

  var _mode = _Mode.none;
  double _vScroll = 0;
  double _zoomBase = 80;
  double _width = 0;
  String? _dragClipId;
  int _grabOffsetUs = 0;
  String? _dragTrackId;

  EditorController get editor => widget.editor;
  PreviewEngine get engine => widget.engine;
  int get _playhead => engine.position.value;
  double get _pps => editor.pixelsPerSecond;
  double get _center => _width / 2;

  double _x(int us) => _center + (us - _playhead) / usPerSecond * _pps;
  int _time(double x) =>
      _playhead + ((x - _center) / _pps * usPerSecond).round();
  int get _snapThresholdUs => (_snapPixels / _pps * usPerSecond).round();

  // Zoom -----------------------------------------------------------------

  ({double min, double max}) get _zoomRange => zoomRange(
    width: _width,
    durationUs: editor.project.durationUs,
    fps: editor.project.fps,
  );

  double get _fitPps => fitPps(
    width: _width,
    durationUs: editor.project.durationUs,
    playheadUs: _playhead,
    fps: editor.project.fps,
  );

  /// Sets the zoom within its limits, with a tick at the limits and when
  /// passing the zoom that fits the whole project.
  void _setZoom(double pps) {
    final range = _zoomRange;
    final next = pps.clamp(range.min, range.max);
    final limit = next == range.min || next == range.max;
    final side = (next - _fitPps).sign;
    if ((limit && !_atLimit) ||
        (_lastFitSide != null && side != 0 && side != _lastFitSide)) {
      HapticFeedback.selectionClick();
    }
    _atLimit = limit;
    if (side != 0) _lastFitSide = side;
    editor.setZoom(next);
    _flashScale();
  }

  void _flashScale() {
    _scaleTimer?.cancel();
    if (!_showScale) setState(() => _showScale = true);
    _scaleTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _showScale = false);
    });
  }

  void _animateZoom(double to) {
    final range = _zoomRange;
    _zoomFrom = _pps;
    _zoomTo = to.clamp(range.min, range.max);
    _zoomAnim.forward(from: 0);
  }

  void _onZoomTick() {
    final t = Curves.easeOutCubic.transform(_zoomAnim.value);
    final a = math.log(_zoomFrom), b = math.log(_zoomTo);
    _setZoom(math.exp(a + (b - a) * t));
  }

  void _zoomBy(double factor) {
    _beforeFit = null;
    _animateZoom(_pps * factor);
  }

  /// Fits the whole project; again, back to the zoom before.
  void _toggleFit() {
    final fit = _fitPps;
    final back = _beforeFit;
    if (back != null && (_pps - fit).abs() < 0.01 * fit) {
      _beforeFit = null;
      _animateZoom(back);
    } else {
      _beforeFit = _pps;
      _animateZoom(fit);
    }
  }

  /// Row tops in content coordinates, before vertical scrolling.
  List<double> _rowTops(Project p) {
    final tops = <double>[];
    var y = _rulerHeight + _coverHeight + 4;
    for (final t in p.tracks) {
      tops.add(y);
      y += rowHeight(t.kind) + _rowGap;
    }
    tops.add(y);
    return tops;
  }

  /// Thin lines between channels, centered in the gaps between rows.
  List<Widget> _separators(List<double> tops) => [
    for (var i = 1; i < tops.length; i++)
      Positioned(
        left: 0,
        right: 0,
        top: tops[i] - _vScroll - _rowGap / 2 - 0.5,
        height: 1,
        child: IgnorePointer(
          child: ColoredBox(color: Brand.of(context).outline),
        ),
      ),
  ];

  /// The rows and, under them, the add channel button, which ends the
  /// content flush with the bottom when scrolled all the way.
  double _contentHeight(Project p) => _addTop(_rowTops(p)) + _addHeight;

  /// Top of the add channel button: just under the last separator.
  double _addTop(List<double> tops) => tops.last - _rowGap / 2 + 0.5;

  ({Track track, Clip clip})? _hitClip(Offset pos) {
    // The ruler covers rows scrolled up under it.
    if (pos.dy < _rulerHeight) return null;
    final p = editor.project;
    final tops = _rowTops(p);
    final t = _time(pos.dx);
    for (var i = 0; i < p.tracks.length; i++) {
      final top = tops[i] - _vScroll;
      final track = p.tracks[i];
      if (pos.dy < top || pos.dy > top + rowHeight(track.kind)) continue;
      for (final c in track.clips) {
        if (t >= c.startUs && t <= c.endUs) return (track: track, clip: c);
      }
    }
    return null;
  }

  /// The trim handle of the selected clip under [pos], if any.
  _Mode? _hitHandle(Offset pos) {
    final sel = editor.selection;
    if (sel == null || pos.dy < _rulerHeight) return null;
    final p = editor.project;
    final i = p.tracks.indexWhere((t) => t.id == sel.track.id);
    final top = _rowTops(p)[i] - _vScroll;
    if (pos.dy < top - 8 || pos.dy > top + rowHeight(sel.track.kind) + 8) {
      return null;
    }
    // Generous touch zones: 24 px each side of the edge.
    if ((pos.dx - _x(sel.clip.startUs)).abs() < 24) return _Mode.trimStart;
    if ((pos.dx - _x(sel.clip.endUs)).abs() < 24) return _Mode.trimEnd;
    return null;
  }

  /// The junction under [pos] that takes a transition: its left clip.
  String? _hitTransitionNode(Offset pos) {
    if (pos.dy < _rulerHeight) return null;
    final p = editor.project;
    final tops = _rowTops(p);
    for (var i = 0; i < p.tracks.length; i++) {
      final track = p.tracks[i];
      if (!supportsTransitions(track.kind)) continue;
      final cy = tops[i] - _vScroll + rowHeight(track.kind) / 2;
      for (final c in track.clips) {
        final next = adjacentNext(track, c);
        if (next == null) continue;
        if (math.min(c.durationUs, next.durationUs) / usPerSecond * _pps < 44) {
          continue;
        }
        if ((pos.dx - _x(c.endUs)).abs() < 22 && (pos.dy - cy).abs() < 22) {
          return c.id;
        }
      }
    }
    return null;
  }

  int? _trackIndexAt(double y) {
    final p = editor.project;
    final tops = _rowTops(p);
    for (var i = 0; i < p.tracks.length; i++) {
      final top = tops[i] - _vScroll;
      if (y >= top - _rowGap / 2 &&
          y < top + rowHeight(p.tracks[i].kind) + _rowGap / 2) {
        return i;
      }
    }
    return null;
  }

  void _setGuide(int? us) {
    if (us != null && editor.snapGuideUs != us) HapticFeedback.selectionClick();
    editor.setSnapGuide(us);
  }

  // Gestures -------------------------------------------------------------

  void _onTapUp(TapUpDetails d) {
    // Double tap on the ruler fits the whole project.
    if (d.localPosition.dy < _rulerHeight) {
      final now = DateTime.now(), last = _lastRulerTap;
      _lastRulerTap = now;
      if (last != null && now.difference(last).inMilliseconds < 350) {
        _lastRulerTap = null;
        _toggleFit();
      }
      return;
    }
    if (d.localPosition.dy < _rulerHeight + _coverHeight - _vScroll) {
      widget.onCoverTap();
      return;
    }
    final node = _hitTransitionNode(d.localPosition);
    if (node != null) {
      widget.onTransitionTap(node);
      return;
    }
    final hit = _hitClip(d.localPosition);
    editor.select(hit?.clip.id == editor.selectedClipId ? null : hit?.clip.id);
  }

  void _onScaleStart(ScaleStartDetails d) {
    _fling.stop();
    if (d.pointerCount >= 2) {
      _zoomAnim.stop();
      _beforeFit = null;
      _mode = _Mode.zoom;
      _zoomBase = _pps;
      return;
    }
    final handle = _hitHandle(d.localFocalPoint);
    if (handle != null) {
      _mode = handle;
      engine.pause();
      editor.beginGesture();
      return;
    }
    _mode = _Mode.scroll;
    engine.pause();
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    switch (_mode) {
      case _Mode.zoom:
        _setZoom(_zoomBase * d.horizontalScale);
      case _Mode.scroll:
        if (d.pointerCount >= 2) {
          _zoomAnim.stop();
          _beforeFit = null;
          _mode = _Mode.zoom;
          _zoomBase = _pps / d.horizontalScale;
          return;
        }
        engine.seek(
          _playhead - (d.focalPointDelta.dx / _pps * usPerSecond).round(),
        );
        final maxV = math.max(
          0.0,
          _contentHeight(editor.project) - context.size!.height,
        );
        setState(
          () => _vScroll = (_vScroll - d.focalPointDelta.dy).clamp(0, maxV),
        );
      case _Mode.trimStart:
      case _Mode.trimEnd:
        final id = editor.selectedClipId!;
        final targets = snapTargets(
          editor.gestureBase,
          excludeClipId: id,
          playheadUs: _playhead,
        );
        final snap = snapEdge(
          _time(d.localFocalPoint.dx),
          targets,
          _snapThresholdUs,
        );
        _setGuide(snap.guideUs);
        editor.updateGesture(
          _mode == _Mode.trimStart
              ? trimStart(editor.gestureBase, id, snap.valueUs)
              : trimEnd(editor.gestureBase, id, snap.valueUs),
        );
      case _Mode.none:
      case _Mode.move:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    switch (_mode) {
      case _Mode.scroll:
        final v = -d.velocity.pixelsPerSecond.dx / _pps * usPerSecond;
        if (v.abs() > 200000) {
          _fling.value = _playhead.toDouble();
          _fling.animateWith(FrictionSimulation(0.05, _playhead.toDouble(), v));
        }
      case _Mode.trimStart:
      case _Mode.trimEnd:
        editor.endGesture();
      default:
        break;
    }
    _mode = _Mode.none;
  }

  void _onLongPressStart(LongPressStartDetails d) {
    final hit = _hitClip(d.localPosition);
    if (hit == null) return;
    HapticFeedback.mediumImpact();
    engine.pause();
    _fling.stop();
    _mode = _Mode.move;
    _dragClipId = hit.clip.id;
    _dragTrackId = hit.track.id;
    _grabOffsetUs = _time(d.localPosition.dx) - hit.clip.startUs;
    editor.select(hit.clip.id);
    editor.beginGesture();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails d) {
    final id = _dragClipId;
    if (_mode != _Mode.move || id == null) return;
    // Scroll the timeline when the finger nears either edge.
    const edge = 40.0;
    if (d.localPosition.dx < edge) {
      engine.seek(_playhead - (0.04 * usPerSecond * 80 / _pps).round());
    } else if (d.localPosition.dx > _width - edge) {
      engine.seek(_playhead + (0.04 * usPerSecond * 80 / _pps).round());
    }
    final base = editor.gestureBase;
    final clip = base.find(id)!.clip;
    final i = _trackIndexAt(d.localPosition.dy);
    if (i != null) {
      final target = base.tracks[i];
      if (trackAccepts(target.kind, clip.kind)) _dragTrackId = target.id;
    }
    final desired = _time(d.localPosition.dx) - _grabOffsetUs;
    final targets = snapTargets(base, excludeClipId: id, playheadUs: _playhead);
    final snap = snapMove(desired, clip.durationUs, targets, _snapThresholdUs);
    _setGuide(snap.guideUs);
    editor.updateGesture(moveClip(base, id, _dragTrackId!, snap.valueUs));
  }

  void _onLongPressEnd(LongPressEndDetails d) {
    if (_mode != _Mode.move) return;
    _mode = _Mode.none;
    _dragClipId = null;
    editor.endGesture();
  }

  @override
  void dispose() {
    _fling.dispose();
    _zoomAnim.dispose();
    _scaleTimer?.cancel();
    super.dispose();
  }

  // Drawing ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Brand.of(context).timeline,
      child: ListenableBuilder(
        listenable: Listenable.merge([editor, engine.position]),
        builder: (context, _) {
          final p = editor.project;
          final tops = _rowTops(p);
          return Row(
            children: [
              SizedBox(width: _headerWidth, child: _headers(p, tops)),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    _width = box.maxWidth;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: _onTapUp,
                      onScaleStart: _onScaleStart,
                      onScaleUpdate: _onScaleUpdate,
                      onScaleEnd: _onScaleEnd,
                      onLongPressStart: _onLongPressStart,
                      onLongPressMoveUpdate: _onLongPressMoveUpdate,
                      onLongPressEnd: _onLongPressEnd,
                      child: ClipRect(child: _content(p, tops, box.biggest)),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _headers(Project p, List<double> tops) {
    final l10n = AppLocalizations.of(context);
    final range = _zoomRange;
    return ColoredBox(
      color: Brand.of(context).surface,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              clipper: const _BelowRuler(),
              child: Stack(
                children: [
                  ..._separators(tops),
                  Positioned(
                    top: _rulerHeight - _vScroll,
                    left: 0,
                    right: 0,
                    height: _coverHeight,
                    child: _CoverHeader(onTap: widget.onCoverTap),
                  ),
                  for (var i = 0; i < p.tracks.length; i++)
                    // Each label spans the gaps around its row, up to the
                    // separator lines, so its edge cells meet them.
                    Positioned(
                      top: tops[i] - _vScroll - _rowGap / 2 + 0.5,
                      left: 0,
                      right: 0,
                      height: rowHeight(p.tracks[i].kind) + _rowGap - 1,
                      child: _TrackHeader(
                        track: p.tracks[i],
                        onToggleHidden: () =>
                            editor.toggleTrackHidden(p.tracks[i].id),
                        onToggleMuted: () =>
                            editor.toggleTrackMuted(p.tracks[i].id),
                        onMenu: () => widget.onTrackMenu(p.tracks[i]),
                        onMoveUp: i == 0
                            ? null
                            : () => editor.moveChannel(p.tracks[i].id, i - 1),
                        onMoveDown: i == p.tracks.length - 1
                            ? null
                            : () => editor.moveChannel(p.tracks[i].id, i + 1),
                      ),
                    ),
                  // Fills the label column under the last separator, like
                  // a channel label does.
                  Positioned(
                    top: _addTop(tops) - _vScroll,
                    left: 0,
                    right: 0,
                    height: _addHeight,
                    child: _HeaderButton(
                      tooltip: l10n.addChannel,
                      icon: Icons.add,
                      onPressed: widget.onAddChannel,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Zoom controls in the corner above the labels, beside the ruler.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _rulerHeight,
            child: Row(
              children: [
                _ZoomButton(
                  border: Border(
                    right: BorderSide(color: Brand.of(context).outlineStrong),
                    bottom: BorderSide(color: Brand.of(context).outlineStrong),
                  ),
                  tooltip: l10n.zoomOut,
                  icon: Icons.remove,
                  onPressed: _pps > range.min * 1.001
                      ? () => _zoomBy(1 / zoomStep)
                      : null,
                ),
                _ZoomButton(
                  border: Border(
                    right: BorderSide(color: Brand.of(context).outlineStrong),
                    bottom: BorderSide(color: Brand.of(context).outlineStrong),
                  ),
                  tooltip: l10n.zoomFit,
                  icon: Icons.fit_screen_outlined,
                  onPressed: editor.project.durationUs > 0 ? _toggleFit : null,
                ),
                _ZoomButton(
                  border: Border(
                    bottom: BorderSide(color: Brand.of(context).outlineStrong),
                  ),
                  tooltip: l10n.zoomIn,
                  icon: Icons.add,
                  onPressed: _pps < range.max * 0.999
                      ? () => _zoomBy(zoomStep)
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(Project p, List<double> tops, Size size) {
    final l10n = AppLocalizations.of(context);
    // Rows scroll under the ruler, so they are cut off at its bottom edge.
    final children = <Widget>[..._separators(tops)];
    final visibleFrom = _time(-40), visibleTo = _time(size.width + 40);
    for (var i = 0; i < p.tracks.length; i++) {
      final track = p.tracks[i];
      final top = tops[i] - _vScroll;
      final h = rowHeight(track.kind);
      final dimmed =
          track.hidden || (track.kind == ClipKind.audio && track.muted);
      for (final c in track.clips) {
        if (c.endUs < visibleFrom || c.startUs > visibleTo) continue;
        final left = _x(c.startUs);
        children.add(
          Positioned(
            left: left,
            top: top,
            width: math.max(2, _x(c.endUs) - left),
            height: h,
            child: Opacity(
              opacity: dimmed ? 0.4 : 1,
              child: _ClipTile(
                clip: c,
                editor: editor,
                selected: c.id == editor.selectedClipId,
                pixelsPerSecond: _pps,
              ),
            ),
          ),
        );
      }
      if (supportsTransitions(track.kind)) {
        for (final c in track.clips) {
          final next = adjacentNext(track, c);
          if (next == null) continue;
          final x = _x(c.endUs);
          if (x < -20 || x > size.width + 20) continue;
          // Too crowded to tap between short clips: zoom in to reach it.
          if (math.min(c.durationUs, next.durationUs) / usPerSecond * _pps <
              44) {
            continue;
          }
          children.add(
            Positioned(
              left: x - 14,
              top: top + h / 2 - 14,
              width: 28,
              height: 28,
              child: _TransitionNode(hasTransition: c.transitionOut != null),
            ),
          );
        }
      }
    }
    final guide = editor.snapGuideUs;
    if (guide != null) {
      children.add(
        Positioned(
          left: _x(guide) - 1,
          top: _rulerHeight,
          bottom: 0,
          width: 2,
          child: const ColoredBox(color: Brand.yellow),
        ),
      );
    }
    if (p.allClips.isEmpty) {
      children.add(
        Positioned.fill(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.emptyTimeline,
                textAlign: TextAlign.center,
                style: TextStyle(color: Brand.of(context).textMuted),
              ),
            ),
          ),
        ),
      );
    }
    final step = rulerStep(_pps, p.fps);
    return Stack(
      clipBehavior: ui.Clip.hardEdge,
      children: [
        Positioned.fill(
          child: ClipRect(
            clipper: const _BelowRuler(),
            child: Stack(clipBehavior: ui.Clip.hardEdge, children: children),
          ),
        ),
        Positioned(
          top: _rulerHeight + 6,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                opacity: _showScale ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: _ScaleLabel(text: _stepText(l10n, step, p.fps)),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: _rulerHeight,
          child: CustomPaint(
            painter: _RulerPainter(
              _playhead,
              _pps,
              _center,
              p.fps,
              Brand.of(context),
            ),
          ),
        ),
        ..._playheadMarks(),
        // Over the playhead line, since the cover has no place in time;
        // it scrolls with the channels and goes under the ruler.
        Positioned.fill(
          child: ClipRect(
            clipper: const _BelowRuler(),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: _rulerHeight - _vScroll,
                  height: _coverHeight,
                  child: _CoverBand(editor: editor, onTap: widget.onCoverTap),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// What one ruler step spans, in words.
  static String _stepText(AppLocalizations l10n, int frames, int fps) {
    if (frames < fps) return l10n.zoomTick(l10n.spanFrames(frames));
    final seconds = frames ~/ fps;
    return l10n.zoomTick(
      seconds >= 60 && seconds % 60 == 0
          ? l10n.spanMinutes(seconds ~/ 60)
          : l10n.spanSeconds(seconds),
    );
  }

  List<Widget> _playheadMarks() => [
    Positioned(
      left: _center - 1,
      top: 0,
      bottom: 0,
      width: 2,
      child: IgnorePointer(child: ColoredBox(color: Brand.of(context).text)),
    ),
    Positioned(
      left: _center - 6,
      top: 0,
      width: 12,
      height: 9,
      child: IgnorePointer(
        child: CustomPaint(
          painter: _PlayheadCapPainter(Brand.of(context).text),
        ),
      ),
    ),
  ];
}

/// Everything below the ruler.
class _BelowRuler extends CustomClipper<Rect> {
  const _BelowRuler();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, _rulerHeight, size.width, size.height);

  @override
  bool shouldReclip(_BelowRuler oldClipper) => false;
}

/// A small downward triangle on top of the playhead line.
class _PlayheadCapPainter extends CustomPainter {
  const _PlayheadCapPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_PlayheadCapPainter old) => old.color != color;
}

/// Two lines under the cover channel, setting it apart from the channels
/// that play in time.
Border _coverDivider(BuildContext context) => Border(
  bottom: BorderSide(color: Brand.of(context).outlineStrong, width: 3),
);

class _CoverHeader extends StatelessWidget {
  const _CoverHeader({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Brand.of(context).surface,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(border: _coverDivider(context)),
          child: Row(
            children: [
              const SizedBox(
                width: 4,
                height: double.infinity,
                child: ColoredBox(color: Brand.cover),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.photo_outlined, size: 18, color: Brand.cover),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.cover,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Brand.of(context).text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover channel: the cover, small, pinned at the left, or an
/// invitation to add one. Taps reach the timeline, which opens the editor.
class _CoverBand extends StatelessWidget {
  const _CoverBand({required this.editor, required this.onTap});

  final EditorController editor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cover = editor.project.cover;
    final ratio = editor.project.aspect.ratio;
    const thumbHeight = 36.0;
    final thumbWidth = (thumbHeight * ratio).clamp(20.0, 72.0);
    final String title, subtitle;
    if (cover == null) {
      title = l10n.coverAdd;
      subtitle = l10n.coverAddHint;
    } else {
      title = cover.title.trim().isNotEmpty
          ? cover.title.trim().replaceAll('\n', ' ')
          : l10n.cover;
      subtitle = cover.source == CoverSource.frame
          ? l10n.coverFromFrameAt(formatPrecise(cover.atUs))
          : l10n.coverFromPhoto;
    }
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            Brand.cover.withValues(alpha: 0.06),
            Brand.of(context).timeline,
          ),
          border: _coverDivider(context),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
          child: Row(
            children: [
              SizedBox(
                width: thumbWidth,
                height: thumbHeight,
                child: cover == null
                    ? const CustomPaint(
                        painter: _DashedBoxPainter(Brand.cover),
                        child: Center(
                          child: Icon(Icons.add, size: 18, color: Brand.cover),
                        ),
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Brand.cover, width: 1.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4.5),
                          child: ValueListenableBuilder(
                            valueListenable: editor.coverPreview,
                            builder: (context, png, _) => png == null
                                ? ColoredBox(
                                    color: Brand.of(context).surfaceHigh,
                                  )
                                : Image.memory(
                                    png,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                  ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Brand.of(context).text,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Brand.of(context).textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                cover == null ? Icons.chevron_right : Icons.edit_outlined,
                size: 18,
                color: Brand.of(context).textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  const _DashedBoxPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(6),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter old) => old.color != color;
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    // Square and edge to edge, with a line under it like the separators.
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Brand.of(context).outlineStrong),
            ),
          ),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              semanticLabel: tooltip,
              color: Brand.of(context).textMuted,
            ),
          ),
        ),
      ),
    ),
  );
}

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({
    required this.track,
    required this.onToggleHidden,
    required this.onToggleMuted,
    required this.onMenu,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final Track track;
  final VoidCallback onToggleHidden;
  final VoidCallback onToggleMuted;
  final VoidCallback onMenu;

  /// Null at the top or bottom, where the channel cannot move that way.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final k = track.kind;
    Widget toggle({
      required bool on,
      required IconData onIcon,
      required IconData offIcon,
      required String tooltip,
      required VoidCallback onTap,
    }) => SizedBox(
      width: _cellWidth,
      height: 36,
      // No tooltip: it would take the long press that opens the channel
      // menu. The label still reaches screen readers.
      child: IconButton(
        padding: EdgeInsets.zero,
        iconSize: 18,
        color: on ? Brand.of(context).textMuted : Brand.coral,
        onPressed: onTap,
        icon: Icon(on ? onIcon : offIcon, semanticLabel: tooltip),
      ),
    );
    final eye = toggle(
      on: !track.hidden,
      onIcon: Icons.visibility_outlined,
      offIcon: Icons.visibility_off_outlined,
      tooltip: track.hidden ? l10n.showChannel : l10n.hideChannel,
      onTap: onToggleHidden,
    );
    final speaker = toggle(
      on: !track.muted,
      onIcon: Icons.volume_up_outlined,
      offIcon: Icons.volume_off_outlined,
      tooltip: track.muted ? l10n.unmuteChannel : l10n.muteChannel,
      onTap: onToggleMuted,
    );
    // Two cells flush with the label's right, top and bottom edges: a line
    // on their left and one between them.
    Widget move(IconData icon, String label, VoidCallback? onTap, Border b) {
      final enabled = onTap != null;
      return Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(border: b),
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Icon(
                icon,
                size: 16,
                semanticLabel: label,
                color: enabled
                    ? Brand.of(context).textMuted
                    : Brand.of(context).outlineStrong,
              ),
            ),
          ),
        ),
      );
    }

    final line = BorderSide(color: Brand.of(context).outlineStrong);
    return InkWell(
      onLongPress: onMenu,
      child: Row(
        children: [
          Container(width: 4, color: kindAccent(k)),
          if (k == ClipKind.video) ...[eye, speaker],
          if (k == ClipKind.audio) ...[
            speaker,
            SizedBox(
              width: _cellWidth,
              child: Icon(k.icon, size: 16, color: kindAccent(k)),
            ),
          ],
          if (k == ClipKind.image ||
              k == ClipKind.text ||
              k == ClipKind.effect) ...[
            eye,
            SizedBox(
              width: _cellWidth,
              child: Icon(k.icon, size: 16, color: kindAccent(k)),
            ),
          ],
          const Spacer(),
          // Up and down on the right, stacked to fit the shortest row.
          SizedBox(
            width: _moveWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                move(
                  Icons.keyboard_arrow_up,
                  l10n.moveChannelUp,
                  onMoveUp,
                  Border(left: line, bottom: line),
                ),
                move(
                  Icons.keyboard_arrow_down,
                  l10n.moveChannelDown,
                  onMoveDown,
                  Border(left: line),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransitionNode extends StatelessWidget {
  const _TransitionNode({required this.hasTransition});

  final bool hasTransition;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: hasTransition
          ? Brand.of(context).text
          : Brand.of(context).surfaceHighest,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Brand.of(context).timeline, width: 2),
    ),
    child: Icon(
      hasTransition ? Icons.compare_arrows : Icons.add,
      size: 16,
      color: hasTransition
          ? Brand.of(context).background
          : Brand.of(context).text,
    ),
  );
}

class _ClipTile extends StatelessWidget {
  const _ClipTile({
    required this.clip,
    required this.editor,
    required this.selected,
    required this.pixelsPerSecond,
  });

  final Clip clip;
  final EditorController editor;
  final bool selected;
  final double pixelsPerSecond;

  @override
  Widget build(BuildContext context) {
    final c = clip;
    final label = switch (c.kind) {
      ClipKind.text => c.text ?? '',
      ClipKind.effect => visualEffectName(
        AppLocalizations.of(context),
        c.visualEffect,
      ),
      _ => c.speed != 1 ? '${c.speed}×' : '',
    };
    Widget body;
    switch (c.kind) {
      case ClipKind.video:
      case ClipKind.image:
        body = FutureBuilder<File?>(
          future: editor.thumbnailOf(c),
          builder: (context, snap) => snap.data == null
              ? const SizedBox.expand()
              : Image.file(
                  snap.data!,
                  repeat: ImageRepeat.repeatX,
                  fit: BoxFit.fitHeight,
                  alignment: Alignment.centerLeft,
                  height: double.infinity,
                  width: double.infinity,
                  cacheHeight: 120,
                  opacity: const AlwaysStoppedAnimation(0.85),
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
        );
      case ClipKind.audio:
        body = FutureBuilder<Float32List?>(
          future: editor.waveformOf(c),
          builder: (context, snap) => snap.data == null
              ? const SizedBox.expand()
              : CustomPaint(
                  painter: _WaveformPainter(snap.data!, c, pixelsPerSecond),
                  size: Size.infinite,
                ),
        );
      case ClipKind.text:
      case ClipKind.effect:
        body = const SizedBox.expand();
    }
    return Container(
      decoration: BoxDecoration(
        color: clipColor(c.kind),
        borderRadius: BorderRadius.circular(8),
        border: selected
            ? Border.all(color: Brand.of(context).text, width: 2)
            : null,
      ),
      clipBehavior: ui.Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          body,
          if (c.muted && c.kind.hasSound)
            const Positioned(
              right: 4,
              top: 4,
              child: Icon(Icons.volume_off, size: 14, color: Colors.white),
            ),
          if (label.isNotEmpty)
            Positioned(
              left: selected ? _handleWidth + 4 : 8,
              top: 4,
              right: 4,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(blurRadius: 4)],
                ),
              ),
            ),
          if (selected) ...[
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _handleWidth,
              child: _Handle(),
            ),
            const Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: _handleWidth,
              child: _Handle(),
            ),
          ],
        ],
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: Center(
      child: Container(
        width: 2,
        height: 16,
        decoration: BoxDecoration(
          color: Brand.of(context).background,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    ),
  );
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter(this.peaks, this.clip, this.pps);

  final Float32List peaks;
  final Clip clip;
  final double pps;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF7FE0CD)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2 + 6;
    final maxH = size.height / 2 - 6;
    const step = 4.0;
    for (var x = 0.0; x < size.width; x += step) {
      final sourceUs = clip.sourceInUs + (x / pps * usPerSecond * clip.speed);
      final i = (sourceUs / usPerSecond * MediaService.peaksPerSecond).floor();
      if (i < 0 || i >= peaks.length) continue;
      final h = math.max(1.0, peaks[i] * maxH);
      canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.peaks != peaks || old.pps != pps || !identical(old.clip, clip);
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.playheadUs, this.pps, this.center, this.fps, this.palette);

  final int playheadUs;
  final BrandPalette palette;
  final double pps;
  final double center;
  final int fps;

  @override
  void paint(Canvas canvas, Size size) {
    // Steps count whole frames, so labels land on real frame times.
    final step = rulerStep(pps, fps);
    final frameWidth = pps / fps;
    final tick = Paint()..color = palette.outlineStrong;
    final playFrame = playheadUs / usPerSecond * fps;
    final firstFrame =
        ((playFrame - center / frameWidth) / step).floor() * step;
    for (var f = math.max(0, firstFrame); ; f += step) {
      final x = center + (f - playFrame) * frameWidth;
      if (x > size.width) break;
      canvas.drawLine(Offset(x, size.height - 7), Offset(x, size.height), tick);
      final tp = TextPainter(
        text: TextSpan(
          text: rulerLabel(f, fps, formatClock),
          style: TextStyle(
            color: f % fps == 0 ? palette.textMuted : palette.outlineStrong,
            fontSize: 10,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, 6));
      tp.dispose();
      // Half-step tick between labels.
      final hx = x + step * frameWidth / 2;
      canvas.drawLine(
        Offset(hx, size.height - 3),
        Offset(hx, size.height),
        tick,
      );
    }
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()..color = palette.outline,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.palette != palette ||
      old.playheadUs != playheadUs ||
      old.pps != pps ||
      old.center != center ||
      old.fps != fps;
}

/// A small icon button in the zoom corner.
class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.border,
  });

  /// Lines between the buttons and under them, like the up/down column.
  final Border border;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Expanded(
    child: DecoratedBox(
      decoration: BoxDecoration(border: border),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: Icon(
              icon,
              size: 18,
              semanticLabel: tooltip,
              color: onPressed == null
                  ? Brand.of(context).outlineStrong
                  : Brand.of(context).textMuted,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The ruler scale shown while zooming.
class _ScaleLabel extends StatelessWidget {
  const _ScaleLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
