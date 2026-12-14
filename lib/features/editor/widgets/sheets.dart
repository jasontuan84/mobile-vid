import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/color_effect.dart';
import '../../../domain/presets.dart';
import '../../../domain/project.dart';
import '../../../domain/timeline_ops.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';
import 'format.dart';
import 'timeline.dart' show kindAccent;

/// Opens a sheet that edits the project live and undoes as one step. The
/// barrier is clear so the preview above stays visible.
Future<T?> showEditorSheet<T>(
  BuildContext context,
  EditorController editor,
  WidgetBuilder builder,
) async {
  editor.beginGesture();
  final result = await showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    barrierColor: Colors.transparent,
    backgroundColor: Brand.of(context).surface,
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: builder(context),
      ),
    ),
  );
  editor.endGesture();
  return result;
}

/// Changes the live project inside an editor sheet.
void liveUpdate(
  EditorController editor,
  String clipId,
  Clip Function(Clip) change,
) => editor.updateGesture(updateClip(editor.project, clipId, change));

class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.of(context).textMuted,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
        IconButton.filled(
          tooltip: AppLocalizations.of(context).done,
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.check),
        ),
      ],
    ),
  );
}

class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Brand.of(context).textMuted,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            display,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

// Effects ------------------------------------------------------------------

class EffectsSheet extends StatefulWidget {
  const EffectsSheet({
    super.key,
    required this.editor,
    required this.clipId,
    required this.compare,
  });

  final EditorController editor;

  /// The one clip the effect applies to. Splitting a clip gives each part
  /// its own effect, so a part can be styled on its own.
  final String clipId;
  final ValueNotifier<bool> compare;

  @override
  State<EffectsSheet> createState() => _EffectsSheetState();
}

class _EffectsSheetState extends State<EffectsSheet> {
  late final Clip _sample = widget.editor.project.find(widget.clipId)!.clip;
  late ColorEffect _effect = _sample.effect;
  late double _intensity = _sample.effectIntensity;

  void _apply() {
    final editor = widget.editor;
    editor.updateGesture(
      updateClip(
        editor.gestureBase,
        widget.clipId,
        (c) => c.copyWith(effect: _effect, effectIntensity: _intensity),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sample = _sample;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: l10n.effects),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: ColorEffect.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final e = ColorEffect.values[i];
              final on = e == _effect;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() {
                    _effect = e;
                    if (_intensity == 0) _intensity = 1;
                  });
                  _apply();
                },
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: on ? Brand.coral : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: ColorFiltered(
                          colorFilter: ColorFilter.matrix(e.matrix.values),
                          child: FutureBuilder<File?>(
                            future: widget.editor.thumbnailOf(sample),
                            builder: (context, snap) => snap.data == null
                                ? ColoredBox(color: Brand.of(context).tint)
                                : Image.file(
                                    snap.data!,
                                    fit: BoxFit.cover,
                                    cacheWidth: 200,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      e.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                        color: on ? Brand.coral : Brand.of(context).text,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        LabeledSlider(
          label: l10n.intensity,
          value: _intensity * 100,
          min: 0,
          max: 100,
          divisions: 20,
          display: '${(_intensity * 100).round()}',
          onChanged: _effect == ColorEffect.none
              ? (_) {}
              : (v) {
                  setState(() => _intensity = v / 100);
                  _apply();
                },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTapDown: (_) => widget.compare.value = true,
              onTapUp: (_) => widget.compare.value = false,
              onTapCancel: () => widget.compare.value = false,
              child: Chip(
                avatar: const Icon(Icons.compare, size: 18),
                label: Text(l10n.holdToCompare),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Transitions ---------------------------------------------------------------

class TransitionSheet extends StatefulWidget {
  const TransitionSheet({
    super.key,
    required this.editor,
    required this.engine,
    required this.leftClipId,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final String leftClipId;

  @override
  State<TransitionSheet> createState() => _TransitionSheetState();
}

class _TransitionSheetState extends State<TransitionSheet> {
  late TransitionSpec? _spec = widget.editor.project
      .find(widget.leftClipId)
      ?.clip
      .transitionOut;
  bool _all = false;

  void _apply({bool preview = true}) {
    final editor = widget.editor;
    final base = editor.gestureBase;
    final spec = _spec;
    final next = _all && spec != null
        ? setAllTransitions(base, spec)
        : setTransition(base, widget.leftClipId, spec);
    editor.updateGesture(next);
    final left = next.find(widget.leftClipId)?.clip;
    if (preview && spec != null && left != null) {
      // Play the junction so the user sees the transition.
      widget.engine.seek(left.endUs - spec.durationUs ~/ 2 - 600000);
      widget.engine.play();
    }
  }

  IconData _icon(TransitionType? t) => switch (t) {
    null => Icons.block,
    TransitionType.fade => Icons.gradient,
    TransitionType.dipBlack => Icons.brightness_2_outlined,
    TransitionType.dipWhite => Icons.brightness_5_outlined,
    TransitionType.slideLeft => Icons.west,
    TransitionType.slideRight => Icons.east,
    TransitionType.pushUp => Icons.north,
    TransitionType.wipe => Icons.vertical_split_outlined,
    TransitionType.zoomIn => Icons.zoom_in,
    TransitionType.blur => Icons.blur_on,
    TransitionType.circle => Icons.radio_button_unchecked,
    TransitionType.wipeRight => Icons.keyboard_double_arrow_right,
    TransitionType.wipeUp => Icons.keyboard_double_arrow_up,
    TransitionType.wipeDown => Icons.keyboard_double_arrow_down,
    TransitionType.slideDown => Icons.south,
    TransitionType.smoothLeft => Icons.arrow_back_ios_new,
    TransitionType.smoothRight => Icons.arrow_forward_ios,
    TransitionType.smoothUp => Icons.expand_less,
    TransitionType.smoothDown => Icons.expand_more,
    TransitionType.circleClose => Icons.adjust,
    TransitionType.rectCrop => Icons.crop_square,
    TransitionType.circleCrop => Icons.fiber_manual_record_outlined,
    TransitionType.radial => Icons.av_timer,
    TransitionType.diagonal => Icons.call_made,
    TransitionType.slices => Icons.view_week_outlined,
    TransitionType.bars => Icons.table_rows_outlined,
    TransitionType.openHorizontal => Icons.unfold_more,
    TransitionType.openVertical => Icons.unfold_more_double,
    TransitionType.squeezeH => Icons.compress,
    TransitionType.squeezeV => Icons.width_normal_outlined,
    TransitionType.fadeGrays => Icons.filter_b_and_w,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = widget.editor.project;
    final hit = p.find(widget.leftClipId);
    final next = hit == null ? null : adjacentNext(hit.track, hit.clip);
    final options = <TransitionType?>[null, ...TransitionType.values];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: l10n.transition,
          subtitle: hit == null || next == null
              ? null
              : '${formatClock(hit.clip.endUs)} · ${hit.clip.kind.name} → ${next.kind.name}',
        ),
        // 31 choices: scroll within a box, so the sheet leaves the preview
        // in sight.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.32,
          ),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.95,
            children: [
              for (final t in options)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    setState(
                      () => _spec = t == null
                          ? null
                          : TransitionSpec(
                              type: t,
                              durationUs:
                                  _spec?.durationUs ?? defaultTransitionUs,
                            ),
                    );
                    _apply();
                  },
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 56,
                        decoration: BoxDecoration(
                          color: t == null
                              ? Brand.of(context).surfaceHighest
                              : Brand.of(context).surfaceHigh,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _spec?.type == t
                                ? Brand.coral
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          _icon(t),
                          color: _spec?.type == t
                              ? Brand.coral
                              : Brand.of(context).text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t?.label ?? l10n.noTransition,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: _spec?.type == t
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _spec?.type == t
                              ? Brand.coral
                              : Brand.of(context).text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_spec != null)
          LabeledSlider(
            label: l10n.duration,
            value: _spec!.durationUs / usPerSecond,
            min: minTransitionUs / usPerSecond,
            max: maxTransitionUs / usPerSecond,
            divisions: 18,
            display: formatSeconds(_spec!.durationUs),
            onChanged: (v) {
              setState(
                () => _spec = _spec!.copyWith(
                  durationUs: (v * usPerSecond).round(),
                ),
              );
              _apply(preview: false);
            },
          ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(l10n.applyToAll),
          value: _all,
          onChanged: _spec == null
              ? null
              : (v) {
                  setState(() => _all = v);
                  _apply(preview: false);
                },
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

// Volume and fades -------------------------------------------------------------

class VolumeSheet extends StatefulWidget {
  const VolumeSheet({super.key, required this.editor, required this.clipId});

  final EditorController editor;
  final String clipId;

  @override
  State<VolumeSheet> createState() => _VolumeSheetState();
}

class _VolumeSheetState extends State<VolumeSheet> {
  Clip get _clip => widget.editor.project.find(widget.clipId)!.clip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = _clip;
    final maxFade = (c.durationUs / 2).clamp(0, 3 * usPerSecond) / usPerSecond;
    void set(Clip Function(Clip) change) {
      liveUpdate(widget.editor, widget.clipId, change);
      setState(() {});
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: l10n.volume),
        LabeledSlider(
          label: l10n.volume,
          value: c.volume * 100,
          min: 0,
          max: 200,
          divisions: 40,
          display: '${(c.volume * 100).round()}%',
          onChanged: (v) =>
              set((c) => c.copyWith(volume: v / 100, muted: false)),
        ),
        if (maxFade > 0) ...[
          LabeledSlider(
            label: l10n.fadeIn,
            value: c.fadeInUs / usPerSecond,
            min: 0,
            max: maxFade.toDouble(),
            display: formatSeconds(c.fadeInUs),
            onChanged: (v) =>
                set((c) => c.copyWith(fadeInUs: (v * usPerSecond).round())),
          ),
          LabeledSlider(
            label: l10n.fadeOut,
            value: c.fadeOutUs / usPerSecond,
            min: 0,
            max: maxFade.toDouble(),
            display: formatSeconds(c.fadeOutUs),
            onChanged: (v) =>
                set((c) => c.copyWith(fadeOutUs: (v * usPerSecond).round())),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

// Speed -----------------------------------------------------------------------

class SpeedSheet extends StatefulWidget {
  const SpeedSheet({super.key, required this.editor, required this.clipId});

  final EditorController editor;
  final String clipId;

  @override
  State<SpeedSheet> createState() => _SpeedSheetState();
}

class _SpeedSheetState extends State<SpeedSheet> {
  static const _presets = [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0];

  double get _speed => widget.editor.project.find(widget.clipId)!.clip.speed;

  void _set(double s) {
    widget.editor.updateGesture(
      setSpeed(widget.editor.project, widget.clipId, s),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: l10n.speed),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _presets)
                ChoiceChip(
                  label: Text('$s×'),
                  selected: (_speed - s).abs() < 0.001,
                  onSelected: (_) => _set(s),
                ),
            ],
          ),
        ),
        LabeledSlider(
          label: l10n.speed,
          value: _speed,
          min: 0.25,
          max: 4,
          divisions: 15,
          display: '${_speed.toStringAsFixed(2)}×',
          onChanged: _set,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

// Text ------------------------------------------------------------------------

class TextSheet extends StatefulWidget {
  const TextSheet({super.key, required this.editor, required this.clipId});

  final EditorController editor;
  final String clipId;

  @override
  State<TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<TextSheet> {
  late final _controller = TextEditingController(text: _clip.text);

  Clip get _clip => widget.editor.project.find(widget.clipId)!.clip;

  void _style(TextStyleSpec Function(TextStyleSpec) change) {
    liveUpdate(
      widget.editor,
      widget.clipId,
      (c) => c.copyWith(textStyle: change(c.textStyle)),
    );
    setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = _clip.textStyle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: l10n.text, subtitle: l10n.textDragHint),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _controller,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (v) => liveUpdate(
              widget.editor,
              widget.clipId,
              (c) => c.copyWith(text: v),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextStyleControls(
          style: style,
          onChanged: (next) => _style((_) => next),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Size, color and backdrop of text: for text clips and the cover title.
class TextStyleControls extends StatelessWidget {
  const TextStyleControls({
    super.key,
    required this.style,
    required this.onChanged,
  });

  static const colors = [
    0xFFFFFFFF,
    0xFF000000,
    0xFFF07A68,
    0xFFF5C542,
    0xFF45C2AC,
    0xFF5B95D6,
    0xFFB4A6F7,
    0xFFE7B7C9,
  ];

  final TextStyleSpec style;
  final ValueChanged<TextStyleSpec> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LabeledSlider(
          label: l10n.textSize,
          value: style.sizeFraction * 100,
          min: 2,
          max: 16,
          display: '${(style.sizeFraction * 100).round()}',
          onChanged: (v) => onChanged(style.copyWith(sizeFraction: v / 100)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                child: Text(
                  l10n.textColor,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Brand.of(context).textMuted,
                  ),
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in colors)
                      Semantics(
                        button: true,
                        selected: style.color == c,
                        label: '#${c.toRadixString(16).substring(2)}',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => onChanged(style.copyWith(color: c)),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: style.color == c
                                    ? Brand.coral
                                    : Brand.of(context).outlineStrong,
                                width: style.color == c ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(l10n.textBackground),
          value: style.background >> 24 != 0,
          onChanged: (v) =>
              onChanged(style.copyWith(background: v ? 0xB3000000 : 0)),
        ),
      ],
    );
  }
}

// Add media -----------------------------------------------------------------------

enum AddAction { library, video, photo, frames, audio, text, extract }

class AddMediaSheet extends StatelessWidget {
  const AddMediaSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget tile(
      AddAction a,
      IconData icon,
      Color color,
      String title,
      String hint,
    ) => InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.pop(context, a),
      child: Ink(
        decoration: BoxDecoration(
          color: Brand.of(context).surfaceHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Brand.of(context).background),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.of(context).textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            l10n.addToProject,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        // The library spans the row: a source, not one more kind of file.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.pop(context, AddAction.library),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Brand.coral.withValues(alpha: 0.28),
                    Brand.teal.withValues(alpha: 0.18),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Brand.coral,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.cloud_download_outlined,
                      color: Brand.of(context).background,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.libraryTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          l10n.libraryHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Brand.of(context).textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Brand.of(context).textMuted),
                ],
              ),
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            tile(
              AddAction.video,
              Icons.videocam_outlined,
              Brand.coral,
              l10n.addVideo,
              l10n.addVideoHint,
            ),
            tile(
              AddAction.photo,
              Icons.image_outlined,
              Brand.yellow,
              l10n.addPhoto,
              l10n.addPhotoHint,
            ),
            tile(
              AddAction.frames,
              Icons.burst_mode_outlined,
              Brand.yellow,
              l10n.addFrames,
              l10n.addFramesHint,
            ),
            tile(
              AddAction.audio,
              Icons.music_note_outlined,
              Brand.teal,
              l10n.addAudio,
              l10n.addAudioHint,
            ),
            tile(
              AddAction.text,
              Icons.title,
              Brand.lavender,
              l10n.addText,
              l10n.addTextHint,
            ),
            tile(
              AddAction.extract,
              Icons.graphic_eq,
              Brand.teal,
              l10n.addExtract,
              l10n.addExtractHint,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            l10n.supportedAudio,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Brand.of(context).textMuted,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in importAudioExtensions.where((e) => e != 'aif'))
                Chip(
                  label: Text(e.toUpperCase()),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Text(
            l10n.addedAtPlayhead,
            style: TextStyle(fontSize: 13, color: Brand.of(context).textMuted),
          ),
        ),
      ],
    );
  }
}

/// Lets the user pick which kind of channel to add.
Future<ClipKind?> pickChannelKind(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final names = {
    ClipKind.video: l10n.channelVideo,
    ClipKind.image: l10n.channelImage,
    ClipKind.audio: l10n.channelAudio,
    ClipKind.text: l10n.channelText,
    ClipKind.effect: l10n.channelEffect,
  };
  return showModalBottomSheet<ClipKind>(
    context: context,
    showDragHandle: true,
    backgroundColor: Brand.of(context).surface,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              l10n.addChannel,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          for (final e in names.entries)
            ListTile(
              leading: Icon(e.key.icon, color: kindAccent(e.key)),
              title: Text(e.value),
              onTap: () => Navigator.pop(context, e.key),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Show/hide, mute/unmute or delete a channel.
Future<void> showTrackMenu(
  BuildContext context,
  EditorController editor,
  Track track,
) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Brand.of(context).surface,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (track.kind.isVisual)
            ListTile(
              leading: Icon(
                track.hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              title: Text(track.hidden ? l10n.showChannel : l10n.hideChannel),
              onTap: () {
                editor.toggleTrackHidden(track.id);
                Navigator.pop(context);
              },
            ),
          if (track.kind.hasSound)
            ListTile(
              leading: Icon(
                track.muted
                    ? Icons.volume_up_outlined
                    : Icons.volume_off_outlined,
              ),
              title: Text(track.muted ? l10n.unmuteChannel : l10n.muteChannel),
              onTap: () {
                editor.toggleTrackMuted(track.id);
                Navigator.pop(context);
              },
            ),
          for (final (up, label, icon) in [
            (true, l10n.moveChannelUp, Icons.arrow_upward),
            (false, l10n.moveChannelDown, Icons.arrow_downward),
          ])
            Builder(
              builder: (context) {
                final tracks = editor.project.tracks;
                final i = tracks.indexWhere((t) => t.id == track.id);
                final to = up ? i - 1 : i + 1;
                final can = i >= 0 && to >= 0 && to < tracks.length;
                return ListTile(
                  enabled: can,
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () {
                    editor.moveChannel(track.id, to);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Brand.coral),
            title: Text(
              l10n.deleteChannel,
              style: const TextStyle(color: Brand.coral),
            ),
            onTap: () {
              editor.deleteChannel(track.id);
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Asks which stems to keep when separating vocals from music.
Future<StemChoice?> pickStems(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  Widget option(StemChoice c, IconData icon, String title, String hint) =>
      ListTile(
        leading: Icon(icon, color: Brand.teal),
        title: Text(title),
        subtitle: Text(hint),
        onTap: () => Navigator.pop(context, c),
      );
  return showModalBottomSheet<StemChoice>(
    context: context,
    showDragHandle: true,
    backgroundColor: Brand.of(context).surface,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              l10n.separateTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              l10n.separateHint,
              style: TextStyle(
                fontSize: 12,
                color: Brand.of(context).textMuted,
              ),
            ),
          ),
          option(
            StemChoice.vocals,
            Icons.mic_none,
            l10n.stemVocals,
            l10n.stemVocalsHint,
          ),
          option(
            StemChoice.music,
            Icons.piano_outlined,
            l10n.stemMusic,
            l10n.stemMusicHint,
          ),
          option(
            StemChoice.both,
            Icons.call_split,
            l10n.stemBoth,
            l10n.stemBothHint,
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
