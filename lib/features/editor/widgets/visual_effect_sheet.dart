import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/timeline_ops.dart';
import '../../../domain/visual_effect.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../editor_controller.dart';
import 'sheets.dart';

String visualEffectName(AppLocalizations l10n, VisualEffect? e) => switch (e) {
  VisualEffect.oldFilm => l10n.effectOldFilm,
  null => '',
};

IconData visualEffectIcon(VisualEffect e) => switch (e) {
  VisualEffect.oldFilm => Icons.movie_outlined,
};

/// Asks which effect to add at the playhead.
Future<VisualEffect?> pickVisualEffect(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<VisualEffect>(
    context: context,
    showDragHandle: true,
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
          _EffectStrip(selected: null, onTap: (e) => Navigator.pop(context, e)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
        _EffectStrip(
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

class _EffectStrip extends StatelessWidget {
  const _EffectStrip({required this.selected, required this.onTap});

  final VisualEffect? selected;
  final ValueChanged<VisualEffect> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: VisualEffect.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final e = VisualEffect.values[i];
          final on = e == selected;
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onTap(e),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Brand.effectClip,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: on ? Brand.coral : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    visualEffectIcon(e),
                    size: 32,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  visualEffectName(l10n, e),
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
    );
  }
}
