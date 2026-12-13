import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../domain/presets.dart';
import '../../domain/tags.dart';
import '../../l10n/generated/app_localizations.dart';
import '../home/project_actions.dart' show askProjectName;
import 'editor_controller.dart';

/// Name, tags, aspect ratio, fit mode, audio bitrate and frame rate. Changes
/// apply at once and can be undone from the editor.
class ProjectSettingsPage extends StatelessWidget {
  const ProjectSettingsPage({super.key, required this.editor});

  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: Brand.editorTheme(context),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.projectSettings)),
        body: ListenableBuilder(
          listenable: editor,
          builder: (context, _) {
            final p = editor.project;
            return ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                ListTile(
                  title: Text(l10n.projectName),
                  subtitle: Text(p.name),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    final name = await askProjectName(context, p.name);
                    if (name != null) {
                      editor.updateSettings((p) => p.copyWith(name: name));
                    }
                  },
                ),
                _Section(l10n.tags),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in p.tags)
                        InputChip(
                          label: Text('#$t'),
                          onDeleted: () => editor.updateSettings(
                            (p) => p.copyWith(
                              tags: [
                                for (final x in p.tags)
                                  if (x != t) x,
                              ],
                            ),
                          ),
                          deleteButtonTooltipMessage: l10n.removeTag(t),
                        ),
                      if (p.tags.length < maxTags)
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 18),
                          label: Text(l10n.addTag),
                          onPressed: () => _addTags(context),
                        ),
                    ],
                  ),
                ),
                _Section(l10n.aspectRatio),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.1,
                    children: [
                      for (final a in AspectPreset.values)
                        _AspectTile(
                          preset: a,
                          selected: a == p.aspect,
                          onTap: () => editor.updateSettings(
                            (p) => p.copyWith(aspect: a),
                          ),
                        ),
                    ],
                  ),
                ),
                _Section(l10n.whenMediaDoesntMatch),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<FitMode>(
                    segments: [
                      ButtonSegment(
                        value: FitMode.fit,
                        label: Text(l10n.fitFit),
                      ),
                      ButtonSegment(
                        value: FitMode.fill,
                        label: Text(l10n.fitFill),
                      ),
                      ButtonSegment(
                        value: FitMode.blur,
                        label: Text(l10n.fitBlur),
                      ),
                    ],
                    selected: {p.fitMode},
                    onSelectionChanged: (s) => editor.updateSettings(
                      (p) => p.copyWith(fitMode: s.first),
                    ),
                  ),
                ),
                _Section(l10n.audioBitrate),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final b in audioBitratesKbps)
                        ChoiceChip(
                          label: Text('$b'),
                          selected: b == p.audioBitrateKbps,
                          onSelected: (_) => editor.updateSettings(
                            (p) => p.copyWith(audioBitrateKbps: b),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Text(
                    l10n.audioBitrateHint,
                    style: TextStyle(
                      fontSize: 12,
                      color: Brand.of(context).textMuted,
                    ),
                  ),
                ),
                _Section(l10n.frameRate),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<int>(
                    segments: [
                      for (final f in frameRates)
                        ButtonSegment(value: f, label: Text('$f fps')),
                    ],
                    selected: {p.fps},
                    onSelectionChanged: (s) =>
                        editor.updateSettings((p) => p.copyWith(fps: s.first)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

extension on ProjectSettingsPage {
  /// A sheet to type tags one after another, with the tags of other
  /// projects to pick from.
  Future<void> _addTags(BuildContext context) async {
    final used = await ServicesScope.of(context).store.allTags();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Theme(
        data: Brand.editorTheme(context),
        child: _AddTagsSheet(
          editor: editor,
          suggestions: [for (final u in used) u.tag],
        ),
      ),
    );
  }
}

class _AddTagsSheet extends StatefulWidget {
  const _AddTagsSheet({required this.editor, required this.suggestions});

  final EditorController editor;
  final List<String> suggestions;

  @override
  State<_AddTagsSheet> createState() => _AddTagsSheetState();
}

class _AddTagsSheetState extends State<_AddTagsSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final editor = widget.editor;
    final next = addTag(editor.project.tags, raw);
    if (!identical(next, editor.project.tags)) {
      editor.updateSettings((p) => p.copyWith(tags: next));
    }
    _text.clear();
    setState(() {});
    // Ready for the next one.
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tags = widget.editor.project.tags;
    final typed = foldText(_text.text.trim());
    final full = tags.length >= maxTags;
    final picks = [
      for (final s in widget.suggestions)
        if (!tags.any((t) => sameTag(t, s)) &&
            (typed.isEmpty || foldText(s).contains(typed)))
          s,
    ].take(12).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.addTag, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            focusNode: _focus,
            autofocus: true,
            enabled: !full,
            maxLength: maxTagLength,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              prefixText: '#',
              hintText: full ? l10n.tagsFull(maxTags) : l10n.tagHint,
              counterText: '',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: l10n.addTag,
                icon: const Icon(Icons.keyboard_return),
                onPressed: full ? null : () => _add(_text.text),
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: _add,
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in tags)
                  Chip(
                    label: Text('#$t'),
                    visualDensity: VisualDensity.compact,
                    onDeleted: () {
                      widget.editor.updateSettings(
                        (p) => p.copyWith(
                          tags: [
                            for (final x in p.tags)
                              if (x != t) x,
                          ],
                        ),
                      );
                      setState(() {});
                    },
                  ),
              ],
            ),
          ],
          if (picks.isNotEmpty && !full) ...[
            const SizedBox(height: 16),
            Text(
              l10n.usedTags,
              style: TextStyle(
                fontSize: 12,
                color: Brand.of(context).textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in picks)
                  ActionChip(
                    label: Text('#$s'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _add(s),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.done),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Brand.coral,
      ),
    ),
  );
}

class _AspectTile extends StatelessWidget {
  const _AspectTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AspectPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = preset.iconSize;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: Brand.of(context).surfaceHigh,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? Brand.coral : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: s.width,
                height: s.height,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: selected ? Brand.coral : Brand.of(context).text,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                preset.label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? Brand.coral : Brand.of(context).text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
