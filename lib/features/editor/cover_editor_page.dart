import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';
import '../../domain/color_effect.dart';
import '../../domain/cover.dart';
import '../../domain/presets.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/importer.dart';
import '../../media/text_painter.dart';
import 'editor_controller.dart';
import 'preview_engine.dart';
import 'widgets/format.dart';
import 'widgets/preview.dart';
import 'widgets/sheets.dart';

enum _Tab { picture, title, filter }

/// Makes the project's cover: a frame of the project or a photo, a color
/// filter and a title. Changes stay here until Done, which applies them
/// as one undoable step.
class CoverEditorPage extends StatefulWidget {
  const CoverEditorPage({
    super.key,
    required this.editor,
    required this.engine,
  });

  final EditorController editor;
  final PreviewEngine engine;

  @override
  State<CoverEditorPage> createState() => _CoverEditorPageState();
}

class _CoverEditorPageState extends State<CoverEditorPage> {
  EditorController get editor => widget.editor;
  PreviewEngine get engine => widget.engine;

  late final ProjectCover? _initial = editor.project.cover;
  late ProjectCover _cover =
      _initial ?? ProjectCover(atUs: _frameTime(engine.position.value));

  /// Where the playhead was, to go back there on leaving.
  late final int _returnTo;
  late final _title = TextEditingController(text: _cover.title);

  var _tab = _Tab.picture;
  var _touched = false;
  var _busy = false;
  late var _safeZone = _portrait;

  /// The photo's size as Flutter draws it (after EXIF rotation).
  Size? _photoSize;
  String? _photoSizeOf;

  // Gesture state.
  double _zoomStart = 1;

  bool get _portrait => editor.project.aspect == AspectPreset.portrait9x16;

  @override
  void initState() {
    super.initState();
    _returnTo = engine.position.value;
    engine.pause();
    if (_cover.source == CoverSource.frame) engine.seek(_cover.atUs);
    _loadPhotoSize();
  }

  @override
  void dispose() {
    engine.seek(_returnTo);
    _title.dispose();
    super.dispose();
  }

  int _frameTime(int us) {
    final frame = usPerSecond ~/ editor.project.fps;
    final total = editor.project.durationUs;
    final last = math.max(0, total - frame);
    return ((us / frame).round() * frame).clamp(0, last);
  }

  void _update(ProjectCover next) {
    setState(() {
      _cover = next;
      _touched = true;
    });
  }

  // Picture ----------------------------------------------------------------

  Future<void> _loadPhotoSize() async {
    final media = _cover.media;
    if (media == null || media == _photoSizeOf) return;
    _photoSizeOf = media;
    final stream = FileImage(File(editor.mediaPath(media)))
        .resolve(ImageConfiguration.empty);
    final done = Completer<Size?>();
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!done.isCompleted) {
          done.complete(
            Size(info.image.width.toDouble(), info.image.height.toDouble()),
          );
        }
        stream.removeListener(listener);
      },
      onError: (_, _) {
        if (!done.isCompleted) done.complete(null);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    final size = await done.future;
    if (mounted && _photoSizeOf == media) setState(() => _photoSize = size);
  }

  Future<void> _useFrame() async {
    _update(_cover.copyWith(source: CoverSource.frame));
    engine.seek(_cover.atUs);
  }

  Future<void> _pickPhoto() async {
    final paths = await pickMedia(PickKind.photo, multiple: false);
    if (paths.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final imported = await editor.services.media.import(
        editor.project.id,
        paths.first,
      );
      if (!mounted) return;
      _update(
        _cover.copyWith(
          source: CoverSource.image,
          media: imported.fileName,
          mediaWidth: imported.info.width,
          mediaHeight: imported.info.height,
          zoom: 1,
          cx: 0.5,
          cy: 0.5,
        ),
      );
      _photoSize = null;
      await _loadPhotoSize();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).importFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _usePhoto() async {
    if (_cover.media == null) {
      await _pickPhoto();
    } else {
      _update(_cover.copyWith(source: CoverSource.image));
    }
  }

  void _seekFrame(int us) {
    final t = _frameTime(us);
    if (t == _cover.atUs) return;
    HapticFeedback.selectionClick();
    _update(_cover.copyWith(atUs: t));
    engine.seek(t);
  }

  // Saving -----------------------------------------------------------------

  Future<void> _done() async {
    final next = _cover.copyWith(title: _title.text);
    if (next != _initial || _initial == null) {
      await editor.setCover(next);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.coverDiscardTitle),
        content: Text(l10n.coverDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keepEditing),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.discard),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _close() async {
    if (_touched && !await _confirmDiscard()) return;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _saveToGallery() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final project = editor.project.copyWith(
        cover: _cover.copyWith(title: _title.text),
      );
      final size = project.aspect.frameSize(ExportResolution.p1080.shortSide);
      final dir = Directory(
        '${editor.services.store.cacheDir(project.id).path}/cover',
      );
      await dir.create(recursive: true);
      final safeName = project.name.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
      final file = await editor.services.covers.writeJpeg(
        project,
        size.width,
        size.height,
        '${dir.path}/${safeName.isEmpty ? 'MobileVID' : safeName}_cover.jpg',
      );
      if (!await Gal.hasPermission(toAlbum: true)) {
        await Gal.requestPermission(toAlbum: true);
      }
      await Gal.putImage(file.path, album: 'MobileVID');
      await file.delete();
      HapticFeedback.lightImpact();
      messenger.showSnackBar(SnackBar(content: Text(l10n.coverSaved)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.coverSaveFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    await editor.setCover(null);
    if (mounted) Navigator.of(context).pop();
  }

  // Building ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: Brand.editorTheme(context),
      child: PopScope(
        canPop: !_touched,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _confirmDiscard() && context.mounted) {
            Navigator.of(context).pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: l10n.close,
              icon: const Icon(Icons.close),
              onPressed: _close,
            ),
            title: Text(l10n.cover),
            actions: [
              PopupMenuButton<String>(
                tooltip: l10n.more,
                onSelected: (v) => switch (v) {
                  'save' => _saveToGallery(),
                  _ => _remove(),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'save',
                    enabled: !_busy,
                    child: ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: Text(l10n.coverSaveImage),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  if (_initial != null)
                    PopupMenuItem(
                      value: 'remove',
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.coverRemove),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  onPressed: _busy ? null : _done,
                  child: Text(l10n.done),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(child: _canvasArea(l10n)),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                _panel(l10n),
                _tabs(l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _canvasArea(AppLocalizations l10n) {
    final ratio = editor.project.aspect.ratio;
    final hint = switch (_tab) {
      _Tab.picture when _cover.source == CoverSource.image =>
        l10n.coverPhotoHint,
      _Tab.picture => l10n.coverFrameHint,
      _Tab.title => l10n.coverTitleHint,
      _Tab.filter => null,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final frame = box.maxWidth / box.maxHeight > ratio
                    ? Size(box.maxHeight * ratio, box.maxHeight)
                    : Size(box.maxWidth, box.maxWidth / ratio);
                return Center(
                  child: SizedBox.fromSize(
                    size: frame,
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Brand.of(context).outlineStrong,
                        ),
                      ),
                      child: _canvas(frame),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Row(
              children: [
                if (hint != null)
                  Expanded(
                    child: Text(
                      hint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.of(context).textMuted,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (_portrait)
                  FilterChip(
                    avatar: const Icon(Icons.crop_free, size: 16),
                    label: Text(l10n.coverSafeZone),
                    tooltip: l10n.coverSafeZoneHint,
                    selected: _safeZone,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (v) => setState(() => _safeZone = v),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _canvas(Size frame) {
    final effect = _cover.effect;
    Widget picture = _cover.source == CoverSource.image
        ? _photo(frame)
        : IgnorePointer(
            child: Preview(editor: editor, engine: engine),
          );
    if (effect != ColorEffect.none) {
      picture = ColorFiltered(
        colorFilter: ColorFilter.matrix(
          effect.matrixAt(_cover.effectIntensity).values,
        ),
        child: picture,
      );
    }
    final title = ListenableBuilder(
      listenable: _title,
      builder: (context, _) => CustomPaint(
        size: frame,
        painter: _TitlePainter(_cover.copyWith(title: _title.text).titleClip),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (_) => _zoomStart = _cover.zoom,
      onScaleUpdate: (d) => _onCanvasGesture(d, frame),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            picture,
            IgnorePointer(child: title),
            if (_safeZone && _portrait)
              const IgnorePointer(child: _SafeZones()),
          ],
        ),
      ),
    );
  }

  void _onCanvasGesture(ScaleUpdateDetails d, Size frame) {
    switch (_tab) {
      case _Tab.picture when _cover.source == CoverSource.image:
        final img = _photoSize;
        if (img == null) return;
        final zoom = (_zoomStart * d.scale).clamp(1.0, 4.0);
        final c = clampCoverCenter(
          imageW: img.width,
          imageH: img.height,
          frameW: frame.width,
          frameH: frame.height,
          zoom: zoom,
          cx: _cover.cx + d.focalPointDelta.dx / frame.width,
          cy: _cover.cy + d.focalPointDelta.dy / frame.height,
        );
        _update(_cover.copyWith(zoom: zoom, cx: c.cx, cy: c.cy));
      case _Tab.title:
        final s = _cover.titleStyle;
        _update(
          _cover.copyWith(
            titleStyle: s.copyWith(
              x: (s.x + d.focalPointDelta.dx / frame.width).clamp(0.0, 1.0),
              y: (s.y + d.focalPointDelta.dy / frame.height).clamp(0.0, 1.0),
            ),
          ),
        );
      default:
    }
  }

  Widget _photo(Size frame) {
    final media = _cover.media;
    final img = _photoSize;
    if (media == null || img == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final r = coverImageRect(
      imageW: img.width,
      imageH: img.height,
      frameW: frame.width,
      frameH: frame.height,
      zoom: _cover.zoom,
      cx: _cover.cx,
      cy: _cover.cy,
    );
    return Stack(
      children: [
        Positioned(
          left: r.left,
          top: r.top,
          width: r.width,
          height: r.height,
          child: Image.file(
            File(editor.mediaPath(media)),
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ],
    );
  }

  Widget _tabs(AppLocalizations l10n) => NavigationBar(
    height: 64,
    selectedIndex: _tab.index,
    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    onDestinationSelected: (i) {
      FocusScope.of(context).unfocus();
      setState(() => _tab = _Tab.values[i]);
    },
    destinations: [
      NavigationDestination(
        icon: const Icon(Icons.photo_outlined),
        selectedIcon: const Icon(Icons.photo),
        label: l10n.coverPicture,
      ),
      NavigationDestination(
        icon: const Icon(Icons.title),
        label: l10n.coverTitle,
      ),
      NavigationDestination(
        icon: const Icon(Icons.auto_awesome_outlined),
        selectedIcon: const Icon(Icons.auto_awesome),
        label: l10n.effects,
      ),
    ],
  );

  Widget _panel(AppLocalizations l10n) => AnimatedSize(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: switch (_tab) {
      _Tab.picture => _picturePanel(l10n),
      _Tab.title => _titlePanel(l10n),
      _Tab.filter => _filterPanel(l10n),
    },
  );

  Widget _picturePanel(AppLocalizations l10n) {
    final fromPhoto = _cover.source == CoverSource.image;
    final empty = editor.project.durationUs <= 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.movie_outlined),
                  label: Text(l10n.coverFromVideo),
                  enabled: !empty,
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(l10n.coverFromPhoto),
                ),
              ],
              selected: {fromPhoto},
              showSelectedIcon: false,
              onSelectionChanged: _busy
                  ? null
                  : (s) => s.first ? _usePhoto() : _useFrame(),
            ),
          ),
          const SizedBox(height: 12),
          if (!fromPhoto && !empty)
            _FrameStrip(editor: editor, atUs: _cover.atUs, onSeek: _seekFrame)
          else if (fromPhoto)
            Row(
              children: [
                Expanded(
                  child: LabeledSlider(
                    label: l10n.coverZoom,
                    value: _cover.zoom,
                    min: 1,
                    max: 4,
                    display: '${_cover.zoom.toStringAsFixed(1)}×',
                    onChanged: (v) {
                      final img = _photoSize;
                      if (img == null) return;
                      final c = clampCoverCenter(
                        imageW: img.width,
                        imageH: img.height,
                        frameW: editor.project.aspect.ratio,
                        frameH: 1,
                        zoom: v,
                        cx: _cover.cx,
                        cy: _cover.cy,
                      );
                      _update(_cover.copyWith(zoom: v, cx: c.cx, cy: c.cy));
                    },
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _pickPhoto,
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(l10n.coverChangePhoto),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _titlePanel(AppLocalizations l10n) => SingleChildScrollView(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _title,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: l10n.coverTitlePlaceholder,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (_) => setState(() => _touched = true),
          ),
        ),
        const SizedBox(height: 4),
        TextStyleControls(
          style: _cover.titleStyle,
          onChanged: (s) => _update(_cover.copyWith(titleStyle: s)),
        ),
      ],
    ),
  );

  Widget _filterPanel(AppLocalizations l10n) {
    final effect = _cover.effect;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: ColorEffect.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final e = ColorEffect.values[i];
                final on = e == effect;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _update(
                    _cover.copyWith(
                      effect: e,
                      effectIntensity: _cover.effectIntensity == 0 ? 1 : null,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: on ? Brand.coral : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: ColorFiltered(
                            colorFilter: ColorFilter.matrix(e.matrix.values),
                            child: _sampleImage(),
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
          LabeledSlider(
            label: l10n.intensity,
            value: _cover.effectIntensity * 100,
            min: 0,
            max: 100,
            divisions: 20,
            display: '${(_cover.effectIntensity * 100).round()}',
            onChanged: effect == ColorEffect.none
                ? (_) {}
                : (v) => _update(_cover.copyWith(effectIntensity: v / 100)),
          ),
        ],
      ),
    );
  }

  /// A small picture of the cover's source, for the filter swatches.
  Widget _sampleImage() {
    final media = _cover.media;
    if (_cover.source == CoverSource.image && media != null) {
      return Image.file(
        File(editor.mediaPath(media)),
        fit: BoxFit.cover,
        cacheWidth: 160,
      );
    }
    final clip = topClipAt(editor.project, _cover.atUs);
    if (clip == null) return ColoredBox(color: Brand.of(context).tint);
    return FutureBuilder<File?>(
      future: editor.thumbnailOf(
        clip.copyWith(sourceInUs: clip.sourceAt(_cover.atUs)),
      ),
      builder: (context, snap) => snap.data == null
          ? ColoredBox(color: Brand.of(context).tint)
          : Image.file(
              snap.data!,
              fit: BoxFit.cover,
              cacheWidth: 160,
              gaplessPlayback: true,
            ),
    );
  }
}

/// The topmost visible photo or video clip at [atUs].
Clip? topClipAt(Project project, int atUs) {
  for (final t in project.tracks) {
    if (t.hidden || t.kind == ClipKind.text || !t.kind.isVisual) continue;
    for (final c in t.clips) {
      if (c.media != null && c.containsUs(atUs)) return c;
    }
  }
  return null;
}

class _TitlePainter extends CustomPainter {
  const _TitlePainter(this.clip);

  final Clip clip;

  @override
  void paint(Canvas canvas, Size size) => paintTextClip(canvas, size, clip);

  @override
  bool shouldRepaint(_TitlePainter old) =>
      old.clip.text != clip.text || old.clip.textStyle != clip.textStyle;
}

/// What TikTok and Reels cover with their buttons and captions.
class _SafeZones extends StatelessWidget {
  const _SafeZones();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Stack(
      children: [
        for (final z in coverSafeZones)
          Positioned(
            left: z.left * box.maxWidth,
            top: z.top * box.maxHeight,
            width: z.width * box.maxWidth,
            height: z.height * box.maxHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Brand.coral.withValues(alpha: 0.16),
                border: Border.all(color: Brand.coral.withValues(alpha: 0.7)),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Frames of the project along a strip, with a box on the chosen one.
/// Drag or tap to choose.
class _FrameStrip extends StatelessWidget {
  const _FrameStrip({
    required this.editor,
    required this.atUs,
    required this.onSeek,
  });

  final EditorController editor;
  final int atUs;
  final ValueChanged<int> onSeek;

  static const _height = 56.0;

  @override
  Widget build(BuildContext context) {
    final total = editor.project.durationUs;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${formatPrecise(atUs)} / ${formatClock(total)}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Brand.of(context).textMuted,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final cell = _height * 0.62;
            final count = math.max(1, (width / cell).ceil());
            void seekAt(double x) =>
                onSeek((x.clamp(0, width) / width * total).round());
            final boxW = cell + 8;
            final left = (atUs / math.max(1, total) * width - boxW / 2).clamp(
              -4.0,
              width - boxW + 4,
            );
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => seekAt(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
              child: SizedBox(
                height: _height + 8,
                child: Stack(
                  clipBehavior: ui.Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 4,
                      height: _height,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Opacity(
                          opacity: 0.75,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < count; i++)
                                Expanded(
                                  child: _StripCell(
                                    editor: editor,
                                    atUs: (total * (i + 0.5) / count).round(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: left,
                      top: 0,
                      width: boxW,
                      height: _height + 8,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _StripCell extends StatelessWidget {
  const _StripCell({required this.editor, required this.atUs});

  final EditorController editor;
  final int atUs;

  @override
  Widget build(BuildContext context) {
    final clip = topClipAt(editor.project, atUs);
    if (clip == null) return const ColoredBox(color: Colors.black);
    return FutureBuilder<File?>(
      future: editor.thumbnailOf(
        clip.copyWith(sourceInUs: clip.sourceAt(atUs)),
      ),
      builder: (context, snap) => snap.data == null
          ? ColoredBox(color: Brand.of(context).surfaceHigh)
          : Image.file(
              snap.data!,
              fit: BoxFit.cover,
              cacheWidth: 120,
              gaplessPlayback: true,
            ),
    );
  }
}
