import 'package:material_ui/material_ui.dart';

import '../../../core/theme/brand.dart';
import '../../../domain/chroma_key.dart';
import '../../../domain/project.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../chroma_shader.dart';
import '../editor_controller.dart';
import '../preview_engine.dart';
import 'preview.dart';
import 'sheets.dart';

/// What the chroma key sheet closed for.
enum ChromaKeyAction { done, pickColor }

/// Green or blue screen removal for one photo or video clip. Low, so the
/// preview stays in view and shows each change.
class ChromaKeySheet extends StatefulWidget {
  const ChromaKeySheet({
    super.key,
    required this.editor,
    required this.engine,
    required this.clipId,
    required this.compare,
    required this.mask,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final String clipId;
  final ValueNotifier<bool> compare;

  /// The clip whose matte the preview shows, if any.
  final ValueNotifier<String?> mask;

  @override
  State<ChromaKeySheet> createState() => _ChromaKeySheetState();
}

class _ChromaKeySheetState extends State<ChromaKeySheet> {
  var _detecting = false;

  Clip? get _clip => widget.editor.project.find(widget.clipId)?.clip;

  void _set(ChromaKey? key) => liveUpdate(
    widget.editor,
    widget.clipId,
    (c) => key == null
        ? c.copyWith(clearChromaKey: true)
        : c.copyWith(chromaKey: key),
  );

  /// Turning on guesses the backdrop from the picture at the playhead.
  Future<void> _toggle(bool on) async {
    if (!on) {
      widget.mask.value = null;
      _set(null);
      return;
    }
    final c = _clip;
    if (c == null) return;
    setState(() => _detecting = true);
    final t = widget.engine.position.value.clamp(c.startUs, c.endUs - 1);
    final found = await detectClipKeyColor(widget.editor, c, t);
    if (!mounted) return;
    setState(() => _detecting = false);
    _set(ChromaKey(color: found ?? ChromaKey.presetGreen));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.editor, widget.mask]),
      builder: (context, _) {
        final found = widget.editor.project.find(widget.clipId);
        if (found == null) return const SizedBox.shrink();
        final key = found.clip.chromaKey;
        final on = key != null;
        final onBottom = identical(
          found.track,
          Preview.baseTrackOf(widget.editor.project),
        );
        void change(ChromaKey Function(ChromaKey k) f) {
          if (key != null) _set(f(key));
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: l10n.chromaKey,
              trailing: _detecting
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Switch(value: on, onChanged: _toggle),
            ),
            if (!ChromaKeyShader.supported)
              _Note(icon: Icons.info_outline, text: l10n.keyNoPreview),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
              child: Row(
                children: [
                  _Swatch(color: key?.color),
                  const SizedBox(width: 12),
                  for (final (preset, label) in [
                    (ChromaKey.presetGreen, l10n.keyGreen),
                    (ChromaKey.presetBlue, l10n.keyBlue),
                  ]) ...[
                    ChoiceChip(
                      label: Text(label),
                      selected: key?.color == preset,
                      onSelected: (_) => _set(
                        (key ?? const ChromaKey()).copyWith(color: preset),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        Navigator.pop(context, ChromaKeyAction.pickColor),
                    icon: const Icon(Icons.colorize, size: 18),
                    label: Text(l10n.pickColor),
                  ),
                ],
              ),
            ),
            _Slider(
              label: l10n.keyStrength,
              value: on
                  ? (key.similarity - 0.01) / (ChromaKey.maxSimilarity - 0.01)
                  : 0,
              enabled: on,
              onChanged: (v) => change(
                (k) => k.copyWith(
                  similarity: 0.01 + v * (ChromaKey.maxSimilarity - 0.01),
                ),
              ),
            ),
            _Slider(
              label: l10n.keySoftness,
              value: on ? key.blend / ChromaKey.maxBlend : 0,
              enabled: on,
              onChanged: (v) =>
                  change((k) => k.copyWith(blend: v * ChromaKey.maxBlend)),
            ),
            _Slider(
              label: l10n.keyDespill,
              value: on ? key.despill : 0,
              enabled: on && key.spill != SpillChannel.none,
              onChanged: (v) => change((k) => k.copyWith(despill: v)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
              child: Row(
                children: [
                  FilterChip(
                    avatar: const Icon(Icons.contrast, size: 18),
                    label: Text(l10n.showMask),
                    selected: widget.mask.value == widget.clipId,
                    onSelected: on
                        ? (v) => widget.mask.value = v ? widget.clipId : null
                        : null,
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTapDown: (_) => widget.compare.value = true,
                    onTapUp: (_) => widget.compare.value = false,
                    onTapCancel: () => widget.compare.value = false,
                    child: Chip(
                      avatar: const Icon(Icons.compare, size: 18),
                      label: Text(l10n.holdToCompare),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: on
                        ? () => _set(ChromaKey(color: key.color))
                        : null,
                    child: Text(l10n.transformReset),
                  ),
                ],
              ),
            ),
            if (on && onBottom)
              _Note(icon: Icons.layers_outlined, text: l10n.keyBottomHint),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final int? color;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color == null
          ? Brand.of(context).surfaceHigh
          : Color(0xFF000000 | color!),
      border: Border.all(color: Brand.of(context).outlineStrong, width: 2),
    ),
    child: color == null
        ? Icon(Icons.block, size: 16, color: Brand.of(context).textMuted)
        : null,
  );
}

/// A 0–100 slider over a 0–1 [value].
class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 20, right: 16),
    child: Row(
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: enabled
                  ? Brand.of(context).textMuted
                  : Brand.of(context).outlineStrong,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, 1),
            onChanged: enabled ? onChanged : null,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '${(value * 100).round()}',
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Brand.of(context).textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              color: Brand.of(context).textMuted,
            ),
          ),
        ),
      ],
    ),
  );
}
