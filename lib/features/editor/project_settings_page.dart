import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';
import '../../domain/presets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../home/project_actions.dart' show askProjectName;
import 'editor_controller.dart';

/// Name, aspect ratio, fit mode, audio bitrate and frame rate. Changes
/// apply at once and can be undone from the editor.
class ProjectSettingsPage extends StatelessWidget {
  const ProjectSettingsPage({super.key, required this.editor});

  final EditorController editor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: Brand.editorTheme(),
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
                    style: const TextStyle(
                      fontSize: 12,
                      color: Brand.textMuted,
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
            color: Brand.surfaceHigh,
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
                    color: selected ? Brand.coral : Brand.text,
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
                  color: selected ? Brand.coral : Brand.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
