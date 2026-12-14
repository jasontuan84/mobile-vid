import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../data/project_store.dart' show newId;
import '../../domain/project.dart' show usPerSecond;
import '../../l10n/generated/app_localizations.dart';
import 'widgets/format.dart';

/// Shows frames of a video to pick stills from. Pops with the chosen
/// times in microseconds, in timeline order, or null when cancelled.
class FramePickerPage extends StatefulWidget {
  const FramePickerPage({
    super.key,
    required this.videoPath,
    required this.workDir,
    this.actionLabel,
  });

  final String videoPath;

  /// The confirm button's text for [count] selected frames. Defaults to
  /// adding them as photos.
  final String Function(AppLocalizations l10n, int count)? actionLabel;

  /// Where the small preview frames are written.
  final Directory workDir;

  @override
  State<FramePickerPage> createState() => _FramePickerPageState();
}

class _Frame {
  _Frame(this.us);

  final int us;
  File? thumb;
}

class _FramePickerPageState extends State<FramePickerPage> {
  late final _video = VideoPlayerController.file(File(widget.videoPath));

  /// This picker's own folder for frames. Names come from frame times, so
  /// two videos of the same length would share them, and Flutter's image
  /// cache, keyed by path, would show the earlier video's frames. Frames
  /// still being made for a closed picker also land here, not in the next.
  late final _dir = Directory('${widget.workDir.path}/${newId()}');
  final _frames = <_Frame>[];
  final _selected = <int>[];
  int _durationUs = 0;
  int _positionUs = 0;
  bool _loading = true;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await _dir.create(recursive: true);
    try {
      await _video.initialize();
    } on Object {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (_disposed) return;
    final duration = _video.value.duration.inMicroseconds;
    // About one frame a second, between 8 and 48 of them.
    final count = (duration / usPerSecond).round().clamp(8, 48);
    setState(() {
      _durationUs = duration;
      for (var i = 0; i < count; i++) {
        _frames.add(_Frame((duration * (i + 0.5) / count).round()));
      }
    });
    _seek(_frames.first.us);
    for (final f in List.of(_frames)) {
      await _thumb(f);
      if (_disposed) return;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _thumb(_Frame f) async {
    final media = ServicesScope.of(context).media;
    final out = File('${_dir.path}/thumb_${f.us}.jpg');
    try {
      await media.grabFrame(
        widget.videoPath,
        f.us,
        out.path,
        width: 240,
        quality: 5,
      );
      if (!_disposed) setState(() => f.thumb = out);
    } on Object {
      // The tile keeps its placeholder.
    }
  }

  void _seek(int us) {
    setState(() => _positionUs = us);
    _video.seekTo(Duration(microseconds: us));
  }

  void _toggle(int us) {
    setState(
      () => _selected.contains(us) ? _selected.remove(us) : _selected.add(us),
    );
    _seek(us);
  }

  /// Adds the frame under the scrubber to the grid and selects it.
  void _addCurrent() {
    final us = _positionUs;
    if (_selected.contains(us)) return;
    if (!_frames.any((f) => f.us == us)) {
      final f = _Frame(us);
      setState(() {
        _frames
          ..add(f)
          ..sort((a, b) => a.us.compareTo(b.us));
      });
      _thumb(f);
    }
    setState(() => _selected.add(us));
  }

  @override
  void dispose() {
    _disposed = true;
    _video.dispose();
    for (final f in _frames) {
      if (f.thumb != null) FileImage(f.thumb!).evict();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = _video.value.isInitialized;
    return Theme(
      data: Brand.editorTheme(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.pickFrames),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () => Navigator.pop(context, [..._selected]..sort()),
                child: Text(
                  widget.actionLabel?.call(l10n, _selected.length) ??
                      l10n.importFrames(_selected.length),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                flex: 5,
                child: ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: ready
                        ? AspectRatio(
                            aspectRatio: _video.value.aspectRatio,
                            child: VideoPlayer(_video),
                          )
                        : const CircularProgressIndicator(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Text(
                      formatPrecise(_positionUs),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: _positionUs.toDouble().clamp(
                          0,
                          math.max(1, _durationUs).toDouble(),
                        ),
                        max: math.max(1, _durationUs).toDouble(),
                        onChanged: ready ? (v) => _seek(v.round()) : null,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: ready ? _addCurrent : null,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(l10n.addThisFrame),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    if (_loading) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        _loading ? l10n.loadingFrames : l10n.framesHint,
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.of(context).textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 6,
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: _frames.length,
                  itemBuilder: (context, i) {
                    final f = _frames[i];
                    final order = _selected.indexOf(f.us);
                    return _FrameTile(
                      frame: f,
                      order: order < 0 ? null : order + 1,
                      onTap: () => _toggle(f.us),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({
    required this.frame,
    required this.order,
    required this.onTap,
  });

  final _Frame frame;

  /// Position in the selection, from 1, or null when not selected.
  final int? order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = order != null;
    return Semantics(
      button: true,
      selected: selected,
      label: formatPrecise(frame.us),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Brand.of(context).surfaceHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? Brand.coral : Colors.transparent,
              width: 3,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (frame.thumb != null)
                Image.file(
                  frame.thumb!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              Positioned(
                left: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    formatClock(frame.us),
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  right: 4,
                  top: 4,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: Brand.coral,
                    child: Text(
                      '$order',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Brand.onCoral,
                      ),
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
