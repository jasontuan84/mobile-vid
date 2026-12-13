import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/timeline_ops.dart';
import '../../../domain/visual_effect.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../editor_controller.dart';
import 'sheets.dart';

String visualEffectName(AppLocalizations l10n, VisualEffect? e) => switch (e) {
  null => '',
  VisualEffect.oldFilm => l10n.effectOldFilm,
  VisualEffect.bwFilm => l10n.effectBwFilm,
  VisualEffect.film8mm => l10n.effectFilm8mm,
  VisualEffect.vhs => l10n.effectVhs,
  VisualEffect.retroTv => l10n.effectRetroTv,
  VisualEffect.noir => l10n.effectNoir,
  VisualEffect.instant => l10n.effectInstant,
  VisualEffect.rgbSplit => l10n.effectRgbSplit,
  VisualEffect.glitch => l10n.effectGlitch,
  VisualEffect.shake => l10n.effectShake,
  VisualEffect.earthquake => l10n.effectEarthquake,
  VisualEffect.pixelate => l10n.effectPixelate,
  VisualEffect.eightBit => l10n.effectEightBit,
  VisualEffect.invert => l10n.effectInvert,
  VisualEffect.popArt => l10n.effectPopArt,
  VisualEffect.mirror => l10n.effectMirror,
  VisualEffect.mirrorVertical => l10n.effectMirrorVertical,
  VisualEffect.kaleidoscope => l10n.effectKaleidoscope,
  VisualEffect.cyberpunk => l10n.effectCyberpunk,
  VisualEffect.nightVision => l10n.effectNightVision,
  VisualEffect.disco => l10n.effectDisco,
  VisualEffect.strobe => l10n.effectStrobe,
  VisualEffect.dreamy => l10n.effectDreamy,
  VisualEffect.snow => l10n.effectSnow,
  VisualEffect.rain => l10n.effectRain,
  VisualEffect.fireflies => l10n.effectFireflies,
  VisualEffect.bubbles => l10n.effectBubbles,
  VisualEffect.hearts => l10n.effectHearts,
  VisualEffect.confetti => l10n.effectConfetti,
  VisualEffect.lightLeak => l10n.effectLightLeak,
};

IconData visualEffectIcon(VisualEffect e) => switch (e) {
  VisualEffect.oldFilm => Icons.movie_outlined,
  VisualEffect.bwFilm => Icons.monochrome_photos_outlined,
  VisualEffect.film8mm => Icons.videocam_outlined,
  VisualEffect.vhs => Icons.videocam_off_outlined,
  VisualEffect.retroTv => Icons.tv_outlined,
  VisualEffect.noir => Icons.contrast,
  VisualEffect.instant => Icons.photo_camera_back_outlined,
  VisualEffect.rgbSplit => Icons.layers_outlined,
  VisualEffect.glitch => Icons.broken_image_outlined,
  VisualEffect.shake => Icons.vibration,
  VisualEffect.earthquake => Icons.waves,
  VisualEffect.pixelate => Icons.grid_on,
  VisualEffect.eightBit => Icons.videogame_asset_outlined,
  VisualEffect.invert => Icons.invert_colors,
  VisualEffect.popArt => Icons.palette_outlined,
  VisualEffect.mirror => Icons.flip,
  VisualEffect.mirrorVertical => Icons.flip_camera_android_outlined,
  VisualEffect.kaleidoscope => Icons.grid_view,
  VisualEffect.cyberpunk => Icons.bolt_outlined,
  VisualEffect.nightVision => Icons.nightlight_outlined,
  VisualEffect.disco => Icons.celebration_outlined,
  VisualEffect.strobe => Icons.flash_on,
  VisualEffect.dreamy => Icons.cloud_outlined,
  VisualEffect.snow => Icons.ac_unit,
  VisualEffect.rain => Icons.water_drop_outlined,
  VisualEffect.fireflies => Icons.flare,
  VisualEffect.bubbles => Icons.bubble_chart_outlined,
  VisualEffect.hearts => Icons.favorite_border,
  VisualEffect.confetti => Icons.auto_awesome,
  VisualEffect.lightLeak => Icons.wb_sunny_outlined,
};

String effectCategoryName(AppLocalizations l10n, EffectCategory c) =>
    switch (c) {
      EffectCategory.retro => l10n.effectCategoryRetro,
      EffectCategory.glitch => l10n.effectCategoryGlitch,
      EffectCategory.stylize => l10n.effectCategoryStylize,
      EffectCategory.particles => l10n.effectCategoryParticles,
    };

/// Tile color by category, so groups read apart at a glance.
Color _categoryColor(EffectCategory c) => switch (c) {
  EffectCategory.retro => const Color(0xFF7A5E17),
  EffectCategory.glitch => const Color(0xFF8E3E33),
  EffectCategory.stylize => const Color(0xFF4C3F8F),
  EffectCategory.particles => Brand.effectClip,
};

/// Asks which effect to add at the playhead.
Future<VisualEffect?> pickVisualEffect(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<VisualEffect>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Brand.of(context).surface,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.visualEffects,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          EffectPicker(selected: null, onTap: (e) => Navigator.pop(context, e)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Text(
              l10n.addedAtPlayhead,
              style: TextStyle(
                fontSize: 13,
                color: Brand.of(context).textMuted,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Changes an effect clip's effect and strength.
class VisualEffectSheet extends StatefulWidget {
  const VisualEffectSheet({
    super.key,
    required this.editor,
    required this.clipId,
  });

  final EditorController editor;
  final String clipId;

  @override
  State<VisualEffectSheet> createState() => _VisualEffectSheetState();
}

class _VisualEffectSheetState extends State<VisualEffectSheet> {
  late final _sample = widget.editor.project.find(widget.clipId)!.clip;
  late VisualEffect _effect = _sample.visualEffect ?? VisualEffect.oldFilm;
  late double _intensity = _sample.effectIntensity;

  void _apply() {
    final editor = widget.editor;
    editor.updateGesture(
      updateClip(
        editor.gestureBase,
        widget.clipId,
        (c) => c.copyWith(visualEffect: _effect, effectIntensity: _intensity),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(title: l10n.visualEffects),
        EffectPicker(
          selected: _effect,
          onTap: (e) {
            setState(() {
              _effect = e;
              if (_intensity == 0) _intensity = 1;
            });
            _apply();
          },
        ),
        const SizedBox(height: 8),
        LabeledSlider(
          label: l10n.intensity,
          value: _intensity * 100,
          min: 0,
          max: 100,
          divisions: 20,
          display: '${(_intensity * 100).round()}',
          onChanged: (v) {
            setState(() => _intensity = v / 100);
            _apply();
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Effects by category: a row of category chips over a row of tiles.
class EffectPicker extends StatefulWidget {
  const EffectPicker({super.key, required this.selected, required this.onTap});

  final VisualEffect? selected;
  final ValueChanged<VisualEffect> onTap;

  @override
  State<EffectPicker> createState() => _EffectPickerState();
}

class _EffectPickerState extends State<EffectPicker> {
  late EffectCategory _category =
      widget.selected?.category ?? EffectCategory.retro;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final effects = [
      for (final e in VisualEffect.values)
        if (e.category == _category) e,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final c in EffectCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(effectCategoryName(l10n, c)),
                    selected: c == _category,
                    onSelected: (_) => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: ListView.separated(
            key: PageStorageKey(_category),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: effects.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final e = effects[i];
              final on = e == widget.selected;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => widget.onTap(e),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: _categoryColor(e.category),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: on ? Brand.coral : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          visualEffectIcon(e),
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        visualEffectName(l10n, e),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                          color: on ? Brand.coral : Brand.of(context).text,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
