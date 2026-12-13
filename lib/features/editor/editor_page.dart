import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../domain/project.dart';
import '../../domain/timeline_ops.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/importer.dart';
import '../../media/media_service.dart' show NotStereoException;
import '../home/home_page.dart' show runWithProgress;
import '../home/project_actions.dart' show askProjectName;
import 'editor_controller.dart';
import 'export_page.dart';
import 'frame_picker_page.dart';
import 'preview_engine.dart';
import 'project_settings_page.dart';
import 'widgets/format.dart';
import 'widgets/preview.dart';
import 'widgets/sheets.dart';
import 'widgets/timeline.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.projectId});

  final String projectId;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  EditorController? _editor;
  PreviewEngine? _engine;
  final _compare = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_editor == null) _load();
  }

  Future<void> _load() async {
    final services = ServicesScope.of(context);
    final project = await services.store.load(widget.projectId);
    if (!mounted) return;
    final editor = EditorController(services, project);
    setState(() {
      _editor = editor;
      _engine = PreviewEngine(editor, this);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _engine?.pause();
      _editor?.save();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engine?.dispose();
    final editor = _editor;
    if (editor != null) editor.save().whenComplete(editor.dispose);
    _compare.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editor = _editor, engine = _engine;
    return Theme(
      data: Brand.editorTheme(),
      child: Scaffold(
        body: SafeArea(
          child: editor == null || engine == null
              ? const Center(child: CircularProgressIndicator())
              : _EditorBody(editor: editor, engine: engine, compare: _compare),
        ),
      ),
    );
  }
}

class _EditorBody extends StatelessWidget {
  const _EditorBody({
    required this.editor,
    required this.engine,
    required this.compare,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final ValueNotifier<bool> compare;

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _addMedia(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    engine.pause();
    final action = await showModalBottomSheet<AddAction>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Brand.surface,
      builder: (_) => const SafeArea(child: AddMediaSheet()),
    );
    if (action == null || !context.mounted) return;
    final at = engine.position.value;
    switch (action) {
      case AddAction.text:
        editor.addText(l10n.defaultText, at);
        if (context.mounted) await _editText(context);
        return;
      case AddAction.extract:
        final paths = await pickMedia(PickKind.video, multiple: false);
        if (paths.isEmpty || !context.mounted) return;
        final ok = await runWithProgress(
          context,
          l10n.extracting,
          () => editor.extractAudioFromFile(paths.first, at),
        );
        if (ok != true && context.mounted) _snack(context, l10n.noAudioInVideo);
        return;
      case AddAction.frames:
        await _addFrames(context, at);
        return;
      case AddAction.video:
      case AddAction.photo:
      case AddAction.audio:
        final paths = await pickMedia(switch (action) {
          AddAction.video => PickKind.video,
          AddAction.photo => PickKind.photo,
          _ => PickKind.audio,
        });
        if (paths.isEmpty || !context.mounted) return;
        final failed = await runWithProgress(
          context,
          l10n.importing,
          () => editor.importAt(paths, at),
        );
        if ((failed ?? 1) > 0 && context.mounted) {
          _snack(context, l10n.importFailed);
        }
    }
  }

  /// Pick a video, choose frames from it and add them as photos.
  Future<void> _addFrames(BuildContext context, int at) async {
    final l10n = AppLocalizations.of(context);
    final paths = await pickMedia(PickKind.video, multiple: false);
    if (paths.isEmpty || !context.mounted) return;
    final work = Directory(
      '${editor.services.store.cacheDir(editor.project.id).path}/frames',
    );
    try {
      final times = await Navigator.of(context).push<List<int>>(
        MaterialPageRoute(
          builder: (_) =>
              FramePickerPage(videoPath: paths.first, workDir: work),
        ),
      );
      if (times == null || times.isEmpty || !context.mounted) return;
      final failed = await runWithProgress(context, l10n.importing, () async {
        final stills = <String>[];
        for (final t in times) {
          final out = '${work.path}/frame_$t.jpg';
          await editor.services.media.grabFrame(paths.first, t, out);
          stills.add(out);
        }
        return editor.importAt(stills, at);
      });
      if ((failed ?? 1) > 0 && context.mounted) {
        _snack(context, l10n.importFailed);
      }
    } finally {
      if (await work.exists()) await work.delete(recursive: true);
    }
  }

  Future<void> _separate(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final id = editor.selectedClipId;
    if (id == null) return;
    engine.pause();
    final keep = await pickStems(context);
    if (keep == null || !context.mounted) return;
    final progress = ValueNotifier(0.0);
    final result = await runWithProgress<String?>(
      context,
      l10n.separating,
      () async {
        try {
          await editor.separate(
            id,
            keep,
            onProgress: (p) => progress.value = p,
          );
          return null;
        } on NotStereoException {
          return l10n.notStereo;
        } on Object {
          return l10n.separateFailed;
        }
      },
      progress: progress,
    );
    progress.dispose();
    if (result != null && context.mounted) _snack(context, result);
  }

  Future<void> _editText(BuildContext context) async {
    final id = editor.selectedClipId;
    if (id == null) return;
    await showEditorSheet<void>(
      context,
      editor,
      (_) => TextSheet(editor: editor, clipId: id),
    );
  }

  Future<void> _effects(BuildContext context) async {
    engine.pause();
    final id = _effectTarget();
    if (id == null) {
      _snack(context, AppLocalizations.of(context).effectsNeedClip);
      return;
    }
    editor.select(id);
    await showEditorSheet<void>(
      context,
      editor,
      (_) => EffectsSheet(editor: editor, clipId: id, compare: compare),
    );
    compare.value = false;
  }

  /// The selected photo or video clip, or else the one on top under the
  /// playhead.
  String? _effectTarget() {
    bool styleable(Clip c) =>
        c.kind == ClipKind.video || c.kind == ClipKind.image;
    final selected = editor.selection?.clip;
    if (selected != null && styleable(selected)) return selected.id;
    final t = engine.position.value;
    for (final track in editor.project.tracks) {
      if (track.hidden) continue;
      for (final c in track.clips) {
        if (styleable(c) && c.containsUs(t)) return c.id;
      }
    }
    return null;
  }

  Future<void> _transition(BuildContext context, String leftClipId) async {
    editor.select(null);
    await showEditorSheet<void>(
      context,
      editor,
      (_) => TransitionSheet(
        editor: editor,
        engine: engine,
        leftClipId: leftClipId,
      ),
    );
    engine.pause();
  }

  Future<void> _extract(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final sel = editor.selection;
    if (sel == null) return;
    if (!sel.clip.hasAudio) {
      _snack(context, l10n.noAudioInVideo);
      return;
    }
    await runWithProgress(
      context,
      l10n.extracting,
      () => editor.extractAudioOf(sel.clip.id),
    );
  }

  void _split(BuildContext context) {
    if (!editor.split(engine.position.value)) {
      _snack(context, AppLocalizations.of(context).splitUnavailable);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    engine.pause();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          icon: const Icon(Icons.delete_outline),
          title: Text(l10n.deleteClipTitle),
          content: Text(l10n.deleteClipBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) return;
    editor.deleteSelected();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.clipDeleted),
          // A snackbar with an action stays open by default; close it on
          // its own so it does not cover the toolbar.
          persist: false,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(label: l10n.undo, onPressed: editor.undo),
        ),
      );
  }

  Future<void> _openSettings(BuildContext context) async {
    engine.pause();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProjectSettingsPage(editor: editor),
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    engine.pause();
    if (editor.project.durationUs <= 0) {
      _snack(context, AppLocalizations.of(context).exportEmpty);
      return;
    }
    await editor.save();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExportPage(project: editor.project),
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final name = await askProjectName(context, editor.project.name);
    if (name != null) editor.updateSettings((p) => p.copyWith(name: name));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: editor,
      builder: (context, _) => Column(
        children: [
          SizedBox(
            height: 56,
            child: Row(
              children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => _rename(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        editor.project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.undo,
                  onPressed: editor.canUndo ? editor.undo : null,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: l10n.redo,
                  onPressed: editor.canRedo ? editor.redo : null,
                  icon: const Icon(Icons.redo),
                ),
                IconButton(
                  tooltip: l10n.projectSettings,
                  onPressed: () => _openSettings(context),
                  icon: const Icon(Icons.tune),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8, left: 4),
                  child: FilledButton(
                    onPressed: () => _export(context),
                    child: Text(l10n.export),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 9,
            child: ColoredBox(
              color: const Color(0xFF05060D),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _PreviewArea(
                  editor: editor,
                  engine: engine,
                  compare: compare,
                ),
              ),
            ),
          ),
          _Transport(editor: editor, engine: engine),
          Expanded(
            flex: 8,
            child: Timeline(
              editor: editor,
              engine: engine,
              onTransitionTap: (id) => _transition(context, id),
              onTrackMenu: (t) => showTrackMenu(context, editor, t),
              onAddChannel: () async {
                final kind = await pickChannelKind(context);
                if (kind != null) editor.addChannel(kind);
              },
            ),
          ),
          _Toolbar(
            editor: editor,
            onMedia: () => _addMedia(context),
            onText: () async {
              editor.addText(l10n.defaultText, engine.position.value);
              await _editText(context);
            },
            onEffects: () => _effects(context),
            onRatio: () => _openSettings(context),
            onSplit: () => _split(context),
            onVolume: () => showEditorSheet<void>(
              context,
              editor,
              (_) =>
                  VolumeSheet(editor: editor, clipId: editor.selectedClipId!),
            ),
            onSpeed: () => showEditorSheet<void>(
              context,
              editor,
              (_) => SpeedSheet(editor: editor, clipId: editor.selectedClipId!),
            ),
            onExtract: () => _extract(context),
            onSeparate: () => _separate(context),
            onEditText: () => _editText(context),
            onDelete: () => _delete(context),
          ),
        ],
      ),
    );
  }
}

/// The preview with tap to play and drag to move the selected text.
class _PreviewArea extends StatelessWidget {
  const _PreviewArea({
    required this.editor,
    required this.engine,
    required this.compare,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final ValueNotifier<bool> compare;

  @override
  Widget build(BuildContext context) {
    final sel = editor.selection;
    final dragText = sel != null && sel.clip.kind == ClipKind.text;
    return LayoutBuilder(
      builder: (context, box) {
        final ratio = editor.project.aspect.ratio;
        final frame = box.maxWidth / box.maxHeight > ratio
            ? Size(box.maxHeight * ratio, box.maxHeight)
            : Size(box.maxWidth, box.maxWidth / ratio);
        return GestureDetector(
          onTap: engine.toggle,
          onPanStart: dragText ? (_) => editor.beginGesture() : null,
          onPanUpdate: dragText
              ? (d) => editor.updateGesture(
                  updateClip(editor.project, sel.clip.id, (c) {
                    final s = c.textStyle;
                    return c.copyWith(
                      textStyle: s.copyWith(
                        x: (s.x + d.delta.dx / frame.width).clamp(0.0, 1.0),
                        y: (s.y + d.delta.dy / frame.height).clamp(0.0, 1.0),
                      ),
                    );
                  }),
                )
              : null,
          onPanEnd: dragText ? (_) => editor.endGesture() : null,
          child: ValueListenableBuilder<bool>(
            valueListenable: compare,
            builder: (context, original, _) => Preview(
              editor: editor,
              engine: engine,
              compareOriginal: original,
            ),
          ),
        );
      },
    );
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.editor, required this.engine});

  final EditorController editor;
  final PreviewEngine engine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: engine.position,
                builder: (context, t, _) => Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: formatPrecise(t)),
                      TextSpan(
                        text: ' / ${formatClock(editor.project.durationUs)}',
                        style: const TextStyle(color: Brand.textMuted),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.jumpStart,
              onPressed: () => engine.seek(0),
              icon: const Icon(Icons.skip_previous),
            ),
            ListenableBuilder(
              listenable: engine,
              builder: (context, _) => IconButton.filled(
                tooltip: engine.playing ? l10n.pause : l10n.play,
                style: IconButton.styleFrom(
                  backgroundColor: Brand.text,
                  foregroundColor: Brand.background,
                  fixedSize: const Size(56, 56),
                ),
                iconSize: 30,
                onPressed: engine.toggle,
                icon: Icon(engine.playing ? Icons.pause : Icons.play_arrow),
              ),
            ),
            IconButton(
              tooltip: l10n.jumpEnd,
              onPressed: () => engine.seek(editor.project.durationUs),
              icon: const Icon(Icons.skip_next),
            ),
            const Expanded(child: SizedBox()),
          ],
        ),
      ),
    );
  }
}

/// Bottom tools. They change with the selection: nothing selected gives
/// project tools; a selected clip gives tools for its kind.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.editor,
    required this.onMedia,
    required this.onText,
    required this.onEffects,
    required this.onRatio,
    required this.onSplit,
    required this.onVolume,
    required this.onSpeed,
    required this.onExtract,
    required this.onSeparate,
    required this.onEditText,
    required this.onDelete,
  });

  final EditorController editor;
  final VoidCallback onMedia;
  final VoidCallback onText;
  final VoidCallback onEffects;
  final VoidCallback onRatio;
  final VoidCallback onSplit;
  final VoidCallback onVolume;
  final VoidCallback onSpeed;
  final VoidCallback onExtract;
  final VoidCallback onSeparate;
  final VoidCallback onEditText;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sel = editor.selection;
    final List<Widget> tools;
    if (sel == null) {
      tools = [
        _Tool(Icons.add_box_outlined, l10n.toolMedia, onMedia),
        _Tool(Icons.title, l10n.toolText, onText),
        _Tool(Icons.content_cut, l10n.toolSplit, onSplit),
        _Tool(Icons.auto_awesome_outlined, l10n.toolEffects, onEffects),
        _Tool(Icons.crop_portrait, l10n.toolRatio, onRatio),
      ];
    } else {
      final c = sel.clip;
      tools = [
        _Tool(Icons.keyboard_arrow_down, l10n.done, () => editor.select(null)),
        if (c.kind == ClipKind.text)
          _Tool(Icons.edit_outlined, l10n.toolEditText, onEditText),
        _Tool(Icons.content_cut, l10n.toolSplit, onSplit, color: Brand.yellow),
        if (c.kind.hasSound)
          _Tool(Icons.volume_up_outlined, l10n.toolVolume, onVolume),
        if (c.kind.hasSourceLength) _Tool(Icons.speed, l10n.toolSpeed, onSpeed),
        if (c.kind == ClipKind.video || c.kind == ClipKind.image)
          _Tool(Icons.auto_awesome_outlined, l10n.toolEffects, onEffects),
        if (c.kind == ClipKind.video && c.hasAudio)
          _Tool(Icons.graphic_eq, l10n.toolExtract, onExtract),
        if (c.kind == ClipKind.audio ||
            (c.kind == ClipKind.video && c.hasAudio))
          _Tool(Icons.call_split, l10n.toolSeparate, onSeparate),
        if (c.kind == ClipKind.video && c.hasAudio)
          _Tool(
            c.muted ? Icons.volume_up_outlined : Icons.volume_off_outlined,
            c.muted ? l10n.toolUnmute : l10n.toolMute,
            () => editor.update(c.id, (c) => c.copyWith(muted: !c.muted)),
          ),
        _Tool(Icons.copy_outlined, l10n.duplicate, editor.duplicateSelected),
        _Tool(Icons.delete_outline, l10n.delete, onDelete, color: Brand.coral),
      ];
    }
    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Brand.surface,
        border: Border(top: BorderSide(color: Brand.outline)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: tools,
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.icon, this.label, this.onTap, {this.color});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 68,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color ?? Brand.text),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: color ?? Brand.text,
            ),
          ),
        ],
      ),
    ),
  );
}
