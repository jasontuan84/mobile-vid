import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../domain/chroma_key.dart';
import '../../domain/clip_transform.dart';
import '../../domain/project.dart';
import '../../domain/timeline_ops.dart';
import '../../domain/transform_ops.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/importer.dart';
import '../../media/media_service.dart' show NotStereoException;
import '../home/home_page.dart' show runWithProgress;
import '../home/project_actions.dart' show askProjectName;
import '../library/library_page.dart';
import 'chroma_shader.dart';
import 'effect_shader.dart';
import 'transition_shader.dart';
import 'editor_controller.dart';
import 'cover_editor_page.dart';
import 'export_page.dart';
import 'frame_picker_page.dart';
import 'preview_engine.dart';
import 'project_settings_page.dart';
import 'widgets/chroma_key_sheet.dart';
import 'widgets/clip_export_sheet.dart';
import 'widgets/eyedropper.dart';
import 'widgets/format.dart';
import 'widgets/preview.dart';
import 'widgets/sheets.dart';
import 'widgets/timeline.dart';
import 'widgets/transform_overlay.dart';
import 'widgets/visual_effect_sheet.dart';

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
  final _mask = ValueNotifier<String?>(null);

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
    // Ready by the time a keyed clip shows; until then clips draw unkeyed.
    ChromaKeyShader.load().then((_) {
      if (mounted) setState(() {});
    });
    TransitionMask.load().then((_) {
      if (mounted) setState(() {});
    });
    VisualEffectShaders.load().then((_) {
      if (mounted) setState(() {});
    });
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
    _mask.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editor = _editor, engine = _engine;
    return Theme(
      data: Brand.editorTheme(context),
      child: Scaffold(
        body: SafeArea(
          child: editor == null || engine == null
              ? const Center(child: CircularProgressIndicator())
              : _EditorBody(
                  editor: editor,
                  engine: engine,
                  compare: _compare,
                  mask: _mask,
                ),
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
    required this.mask,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final ValueNotifier<bool> compare;
  final ValueNotifier<String?> mask;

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
      backgroundColor: Brand.of(context).surface,
      builder: (_) => const SafeArea(child: AddMediaSheet()),
    );
    if (action == null || !context.mounted) return;
    final at = engine.position.value;
    switch (action) {
      case AddAction.library:
        final path = await openLibrary(context);
        if (path == null || !context.mounted) return;
        final failed = await runWithProgress(
          context,
          l10n.importing,
          () => editor.importAt([path], at),
        );
        if ((failed ?? 1) > 0 && context.mounted) {
          _snack(context, l10n.importFailed);
        }
        return;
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

  /// Picks an effect and adds it at the playhead.
  Future<void> _addVisualEffect(BuildContext context) async {
    engine.pause();
    final effect = await pickVisualEffect(context);
    if (effect == null || !context.mounted) return;
    editor.addEffect(effect, engine.position.value);
  }

  Future<void> _editVisualEffect(BuildContext context) async {
    final id = editor.selectedClipId;
    if (id == null) return;
    engine.pause();
    await showEditorSheet<void>(
      context,
      editor,
      (_) => VisualEffectSheet(editor: editor, clipId: id),
    );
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

  /// Opens the chroma key sheet for clip [id], with the playhead inside it.
  /// Picking a color closes the sheet for the eyedropper, which opens it
  /// again when done.
  Future<void> _chromaKey(BuildContext context, String id) async {
    final c = editor.project.find(id)?.clip;
    if (c == null) return;
    engine.pause();
    if (!c.containsUs(engine.position.value)) engine.seek(c.startUs);
    editor.select(id);
    final action = await showEditorSheet<ChromaKeyAction>(
      context,
      editor,
      (_) => ChromaKeySheet(
        editor: editor,
        engine: engine,
        clipId: id,
        compare: compare,
        mask: mask,
      ),
    );
    compare.value = false;
    if (action == ChromaKeyAction.pickColor) {
      editor.startPickingKey(id);
    } else {
      mask.value = null;
    }
  }

  /// The eyedropper took [color] for the clip it was picking for, or was
  /// cancelled; back to the sheet either way.
  void _keyPicked(BuildContext context, int? color) {
    final id = editor.pickingKeyFor;
    if (id == null) return;
    editor.endPickingKey();
    if (color != null) {
      editor.update(
        id,
        (c) => c.copyWith(
          chromaKey: (c.chromaKey ?? const ChromaKey()).copyWith(color: color),
        ),
      );
    }
    _chromaKey(context, id);
  }

  /// Shows handles on the preview for the selected photo or video clip,
  /// with the playhead inside it so the picture is in view.
  void _transform() {
    final c = editor.selection?.clip;
    if (c == null) return;
    engine.pause();
    final t = engine.position.value;
    if (!c.containsUs(t)) engine.seek(c.startUs);
    editor.startTransform(c.id);
  }

  /// Toolbar actions in transform mode.
  void _setTransform(ClipTransform Function(Clip c, BoxSize home) change) {
    final id = editor.transformClipId;
    final found = id == null ? null : editor.project.find(id);
    if (found == null) return;
    final ratio = editor.project.aspect.ratio;
    final home = homeOf(editor.project, found.clip, Size(ratio, 1), engine);
    editor.update(id!, (c) => c.copyWith(transform: change(c, home)));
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
        builder: (_) => ExportPage(
          project: editor.project,
          coverPreview: editor.coverPreview.value,
          onCoverChanged: editor.setCover,
        ),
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
      builder: (context, _) => PopScope(
        // Back leaves transform mode before it leaves the editor.
        canPop: editor.transformClipId == null && editor.pickingKeyFor == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (editor.pickingKeyFor != null) {
            _keyPicked(context, null);
          } else {
            editor.endTransform();
          }
        },
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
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
              // The faint picture outside the frame and the transform
              // handles stay inside the preview, off the play controls.
              child: ClipRect(
                child: ColoredBox(
                  color: Brand.of(context).stage,
                  // Faint diagonal hatching around the frame; the frame's
                  // black covers it, so the edited area stands out.
                  child: CustomPaint(
                    painter: _HatchPainter(_hatchColor(context)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: _PreviewArea(
                        editor: editor,
                        engine: engine,
                        compare: compare,
                        mask: mask,
                        onKeyPicked: (color) => _keyPicked(context, color),
                      ),
                    ),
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
                onCoverTap: () {
                  engine.pause();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          CoverEditorPage(editor: editor, engine: engine),
                    ),
                  );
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
              onVisualEffects: () => _addVisualEffect(context),
              onEditVisualEffect: () => _editVisualEffect(context),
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
                (_) =>
                    SpeedSheet(editor: editor, clipId: editor.selectedClipId!),
              ),
              onExtract: () => _extract(context),
              onSeparate: () => _separate(context),
              onEditText: () => _editText(context),
              onDelete: () => _delete(context),
              onTransform: _transform,
              onChromaKey: () {
                final id = editor.selectedClipId;
                if (id != null) _chromaKey(context, id);
              },
              onExport: () {
                final c = editor.selection?.clip;
                if (c == null) return;
                engine.pause();
                // Changes nothing, so no undo step.
                showEditorSheet<void>(
                  context,
                  editor,
                  (_) => ClipExportSheet(editor: editor, clip: c),
                );
              },
              onTransformTool: (tool) {
                final ratio = editor.project.aspect.ratio;
                switch (tool) {
                  case _TransformTool.done:
                    editor.endTransform();
                  case _TransformTool.reset:
                    _setTransform((_, _) => ClipTransform.identity);
                  case _TransformTool.fit:
                    _setTransform(
                      (c, _) => ClipTransform(
                        flipX: c.transform.flipX,
                        flipY: c.transform.flipY,
                      ),
                    );
                  case _TransformTool.fill:
                    _setTransform((c, home) {
                      final k = fillScale(home, ratio, 1);
                      return ClipTransform(
                        scaleX: k,
                        scaleY: k,
                        flipX: c.transform.flipX,
                        flipY: c.transform.flipY,
                      );
                    });
                  case _TransformTool.rotate:
                    _setTransform((c, _) {
                      final turned =
                          ((c.transform.rotation / 90).round() + 1) * 90;
                      return c.transform.copyWith(
                        rotation: snapRotation(turned.toDouble()).$1,
                      );
                    });
                  case _TransformTool.flipX:
                    _setTransform(
                      (c, _) => c.transform.copyWith(flipX: !c.transform.flipX),
                    );
                  case _TransformTool.flipY:
                    _setTransform(
                      (c, _) => c.transform.copyWith(flipY: !c.transform.flipY),
                    );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The preview with tap to play and drag to move the selected text. In
/// transform mode the frame steps in from the edges and gets handles.
class _PreviewArea extends StatelessWidget {
  const _PreviewArea({
    required this.editor,
    required this.engine,
    required this.compare,
    required this.mask,
    required this.onKeyPicked,
  });

  final EditorController editor;
  final PreviewEngine engine;
  final ValueNotifier<bool> compare;
  final ValueNotifier<String?> mask;

  /// The eyedropper's color, or null when it was cancelled.
  final ValueChanged<int?> onKeyPicked;

  @override
  Widget build(BuildContext context) {
    final sel = editor.selection;
    final transforming = editor.transformClipId;
    final picking = editor.pickingKeyFor;
    final dragText =
        transforming == null && sel != null && sel.clip.kind == ClipKind.text;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: transforming == null ? 0 : transformInset),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, inset, _) => LayoutBuilder(
        builder: (context, box) {
          final ratio = editor.project.aspect.ratio;
          final room = Size(
            math.max(1, box.maxWidth - inset * 2),
            math.max(1, box.maxHeight - inset * 2),
          );
          final frameSize = room.width / room.height > ratio
              ? Size(room.height * ratio, room.height)
              : Size(room.width, room.width / ratio);
          final frame = Alignment.center.inscribe(
            frameSize,
            Offset.zero & box.biggest,
          );
          final preview = ListenableBuilder(
            listenable: Listenable.merge([compare, mask]),
            builder: (context, _) => Preview(
              editor: editor,
              engine: engine,
              compareOriginal: compare.value,
              maskOf: mask.value,
            ),
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: EdgeInsets.all(inset),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (transforming != null)
                      Preview.ghost(
                        editor: editor,
                        engine: engine,
                        ghostOf: transforming,
                      ),
                    GestureDetector(
                      onTap: engine.toggle,
                      onPanStart: dragText
                          ? (_) => editor.beginGesture()
                          : null,
                      onPanUpdate: dragText
                          ? (d) => editor.updateGesture(
                              updateClip(editor.project, sel.clip.id, (c) {
                                final s = c.textStyle;
                                return c.copyWith(
                                  textStyle: s.copyWith(
                                    x: (s.x + d.delta.dx / frame.width).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    y: (s.y + d.delta.dy / frame.height).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                  ),
                                );
                              }),
                            )
                          : null,
                      onPanEnd: dragText ? (_) => editor.endGesture() : null,
                      child: preview,
                    ),
                  ],
                ),
              ),
              // Outline just outside the frame, in the hatching's color.
              Positioned.fromRect(
                rect: frame.inflate(1),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: _hatchColor(context)),
                    ),
                  ),
                ),
              ),
              if (transforming != null)
                TransformOverlay(
                  editor: editor,
                  engine: engine,
                  clipId: transforming,
                  frame: frame,
                ),
              if (picking != null)
                Eyedropper(
                  editor: editor,
                  engine: engine,
                  clipId: picking,
                  frame: frame,
                  onPicked: onKeyPicked,
                  onCancel: () => onKeyPicked(null),
                ),
            ],
          );
        },
      ),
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
                        style: TextStyle(color: Brand.of(context).textMuted),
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
                  backgroundColor: Brand.of(context).text,
                  foregroundColor: Brand.of(context).background,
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
    required this.onVisualEffects,
    required this.onEditVisualEffect,
    required this.onRatio,
    required this.onSplit,
    required this.onVolume,
    required this.onSpeed,
    required this.onExtract,
    required this.onSeparate,
    required this.onEditText,
    required this.onDelete,
    required this.onTransform,
    required this.onTransformTool,
    required this.onChromaKey,
    required this.onExport,
  });

  final EditorController editor;
  final VoidCallback onMedia;
  final VoidCallback onText;
  final VoidCallback onEffects;
  final VoidCallback onVisualEffects;
  final VoidCallback onEditVisualEffect;
  final VoidCallback onRatio;
  final VoidCallback onSplit;
  final VoidCallback onVolume;
  final VoidCallback onSpeed;
  final VoidCallback onExtract;
  final VoidCallback onSeparate;
  final VoidCallback onEditText;
  final VoidCallback onDelete;
  final VoidCallback onTransform;
  final VoidCallback onChromaKey;
  final VoidCallback onExport;
  final ValueChanged<_TransformTool> onTransformTool;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sel = editor.selection;
    final List<Widget> tools;
    if (editor.transformClipId != null && sel != null) {
      final t = sel.clip.transform;
      Widget tool(
        IconData icon,
        String label,
        _TransformTool which, {
        Color? color,
        bool on = false,
      }) => _Tool(
        icon,
        label,
        () => onTransformTool(which),
        color: color ?? (on ? Brand.coral : null),
      );
      tools = [
        tool(Icons.check, l10n.done, _TransformTool.done, color: Brand.teal),
        tool(Icons.restart_alt, l10n.transformReset, _TransformTool.reset),
        tool(Icons.fit_screen_outlined, l10n.fitFit, _TransformTool.fit),
        tool(Icons.crop_free, l10n.fitFill, _TransformTool.fill),
        tool(
          Icons.rotate_90_degrees_cw_outlined,
          l10n.transformRotate,
          _TransformTool.rotate,
        ),
        tool(
          Icons.flip,
          l10n.flipHorizontal,
          _TransformTool.flipX,
          on: t.flipX,
        ),
        _Tool(
          Icons.flip,
          l10n.flipVertical,
          () => onTransformTool(_TransformTool.flipY),
          color: t.flipY ? Brand.coral : null,
          quarterTurns: 1,
        ),
      ];
    } else if (sel == null) {
      tools = [
        _Tool(Icons.add_box_outlined, l10n.toolMedia, onMedia),
        _Tool(Icons.title, l10n.toolText, onText),
        _Tool(Icons.content_cut, l10n.toolSplit, onSplit),
        _Tool(Icons.auto_awesome_outlined, l10n.toolEffects, onEffects),
        _Tool(
          Icons.movie_filter_outlined,
          l10n.toolVisualEffects,
          onVisualEffects,
        ),
        _Tool(Icons.crop_portrait, l10n.toolRatio, onRatio),
      ];
    } else {
      final c = sel.clip;
      tools = [
        _Tool(Icons.keyboard_arrow_down, l10n.done, () => editor.select(null)),
        if (c.kind == ClipKind.text)
          _Tool(Icons.edit_outlined, l10n.toolEditText, onEditText),
        if (c.kind == ClipKind.effect)
          _Tool(
            Icons.movie_filter_outlined,
            l10n.toolEditText,
            onEditVisualEffect,
          ),
        _Tool(Icons.content_cut, l10n.toolSplit, onSplit, color: Brand.yellow),
        if (c.kind.hasSound)
          _Tool(Icons.volume_up_outlined, l10n.toolVolume, onVolume),
        if (c.kind.hasSourceLength) _Tool(Icons.speed, l10n.toolSpeed, onSpeed),
        if (c.kind == ClipKind.video || c.kind == ClipKind.image)
          _Tool(Icons.open_with, l10n.toolTransform, onTransform),
        if (c.kind == ClipKind.video || c.kind == ClipKind.image)
          _Tool(
            Icons.layers_clear_outlined,
            l10n.toolChromaKey,
            onChromaKey,
            color: c.chromaKey != null ? Brand.teal : null,
          ),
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
        if (c.kind != ClipKind.text && c.media != null)
          _Tool(Icons.file_download_outlined, l10n.toolExport, onExport),
        _Tool(Icons.copy_outlined, l10n.duplicate, editor.duplicateSelected),
        _Tool(Icons.delete_outline, l10n.delete, onDelete, color: Brand.coral),
      ];
    }
    // Icon and label are about 36 dp tall; this leaves 7 dp above and
    // below, still a 50 dp target, and gives the rest to the timeline.
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: Brand.of(context).surface,
        border: Border(top: BorderSide(color: Brand.of(context).outline)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: tools,
      ),
    );
  }
}

/// Hatching around the preview frame, and the frame's outline.
Color _hatchColor(BuildContext context) =>
    Brand.of(context).text.withValues(alpha: 0.07);

/// Thin diagonal lines, 45 degrees, evenly spaced.
class _HatchPainter extends CustomPainter {
  const _HatchPainter(this.color);

  final Color color;

  static const _gap = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    // Lines x - y = c, from the bottom left corner to the top right one.
    for (var c = -size.height; c < size.width; c += _gap) {
      canvas.drawLine(
        Offset(c, 0),
        Offset(c + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter old) => old.color != color;
}

enum _TransformTool { done, reset, fit, fill, rotate, flipX, flipY }

class _Tool extends StatelessWidget {
  const _Tool(
    this.icon,
    this.label,
    this.onTap, {
    this.color,
    this.quarterTurns = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 62,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RotatedBox(
            quarterTurns: quarterTurns,
            child: Icon(icon, size: 20, color: color ?? Brand.of(context).text),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: color ?? Brand.of(context).text,
            ),
          ),
        ],
      ),
    ),
  );
}
