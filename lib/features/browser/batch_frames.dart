import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../data/project_store.dart' show newId;
import '../../domain/project.dart' show usPerSecond;
import '../../l10n/generated/app_localizations.dart';
import '../../media/media_library.dart';
import '../editor/widgets/format.dart';

/// How frames are found in each video.
enum FrameMode { evenly, scenes }

/// The frames chosen in [pickBatchFrames]: times in microseconds, in
/// order, for each video.
typedef FrameChoice = List<({MediaEntry video, List<int> times})>;

/// Asks how to find frames in [videos], then shows them all to pick from.
/// Null when cancelled or nothing was picked. [workDir] holds the small
/// preview frames and is the caller's to delete.
Future<FrameChoice?> pickBatchFrames(
  BuildContext context,
  List<MediaEntry> videos,
  Directory workDir, {
  int? selectedCount,
}) async {
  final how = await showModalBottomSheet<({FrameMode mode, int count})>(
    context: context,
    showDragHandle: true,
    backgroundColor: Brand.of(context).surface,
    builder: (_) => _FrameModeSheet(
      videoCount: videos.length,
      selectedCount: selectedCount ?? videos.length,
    ),
  );
  if (how == null || !context.mounted) return null;
  return Navigator.of(context).push<FrameChoice>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _BatchFramePickerPage(
        videos: videos,
        mode: how.mode,
        count: how.count,
        workDir: workDir,
      ),
    ),
  );
}

class _FrameModeSheet extends StatefulWidget {
  const _FrameModeSheet({
    required this.videoCount,
    required this.selectedCount,
  });

  final int videoCount;

  /// All files selected; more than [videoCount] when some are not videos.
  final int selectedCount;

  @override
  State<_FrameModeSheet> createState() => _FrameModeSheetState();
}

class _FrameModeSheetState extends State<_FrameModeSheet> {
  var _mode = FrameMode.evenly;
  var _count = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final muted = Brand.of(context).textMuted;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.framesFromVideos(widget.videoCount),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            if (widget.selectedCount > widget.videoCount) ...[
              const SizedBox(height: 2),
              Text(
                l10n.videosOnlyOf(widget.videoCount, widget.selectedCount),
                style: TextStyle(fontSize: 13, color: muted),
              ),
            ],
            const SizedBox(height: 16),
            SegmentedButton<FrameMode>(
              segments: [
                ButtonSegment(
                  value: FrameMode.evenly,
                  icon: const Icon(Icons.view_week_outlined),
                  label: Text(l10n.framesEvenly),
                ),
                ButtonSegment(
                  value: FrameMode.scenes,
                  icon: const Icon(Icons.movie_filter_outlined),
                  label: Text(l10n.framesScenes),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 16),
            // Both modes keep the same height, so the sheet does not jump.
            SizedBox(
              height: 96,
              child: switch (_mode) {
                FrameMode.evenly => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.framesPerVideo(_count),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Slider(
                      value: _count.toDouble(),
                      min: 4,
                      max: 48,
                      divisions: 11,
                      label: '$_count',
                      onChanged: (v) => setState(() => _count = v.round()),
                    ),
                    Text(
                      l10n.framesEstimate(_count * widget.videoCount),
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
                FrameMode.scenes => Text(
                  l10n.framesScenesHint,
                  style: TextStyle(color: muted),
                ),
              },
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, (mode: _mode, count: _count)),
              child: Text(l10n.continueAction),
            ),
          ],
        ),
      ),
    );
  }
}

class _Frame {
  _Frame(this.us);

  final int us;
  File? thumb;
  bool selected = true;
}

class _VideoFrames {
  _VideoFrames(this.video);

  final MediaEntry video;
  final frames = <_Frame>[];

  /// Frames are known (maybe none); thumbnails may still be coming.
  bool listed = false;
  bool failed = false;
}

/// Every video's frames in a section of its own, all picked at first;
/// tapping one leaves it out. Pops with the frames still picked.
class _BatchFramePickerPage extends StatefulWidget {
  const _BatchFramePickerPage({
    required this.videos,
    required this.mode,
    required this.count,
    required this.workDir,
  });

  final List<MediaEntry> videos;
  final FrameMode mode;
  final int count;
  final Directory workDir;

  @override
  State<_BatchFramePickerPage> createState() => _BatchFramePickerPageState();
}

class _BatchFramePickerPageState extends State<_BatchFramePickerPage> {
  late final _sections = [for (final v in widget.videos) _VideoFrames(v)];

  /// Own folder, so frames of another picker never share a path, and
  /// Flutter's image cache, keyed by path, cannot mix them up.
  late final _dir = Directory('${widget.workDir.path}/${newId()}');
  var _done = 0;
  var _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _sections) {
      for (final f in s.frames) {
        if (f.thumb != null) FileImage(f.thumb!).evict();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    final media = ServicesScope.of(context).media;
    await _dir.create(recursive: true);
    for (final (i, s) in _sections.indexed) {
      if (_disposed) return;
      try {
        final times = switch (widget.mode) {
          FrameMode.evenly => _evenly(
            (await media.probe(s.video.path)).durationUs ?? 0,
          ),
          FrameMode.scenes => await media.sceneTimes(s.video.path),
        };
        if (_disposed) return;
        setState(() {
          s.frames.addAll(times.map(_Frame.new));
          s.listed = true;
        });
        for (final f in s.frames) {
          final out = File('${_dir.path}/v${i}_${f.us}.jpg');
          try {
            await media.grabFrame(
              s.video.path,
              f.us,
              out.path,
              width: 240,
              quality: 5,
            );
            if (_disposed) return;
            setState(() => f.thumb = out);
          } on Object {
            // The tile keeps its placeholder.
          }
        }
      } on Object {
        if (_disposed) return;
        setState(() {
          s.listed = true;
          s.failed = true;
        });
      }
      if (!_disposed) setState(() => _done++);
    }
  }

  List<int> _evenly(int durationUs) {
    if (durationUs <= 0) return const [];
    // No more than about one frame a second.
    final n = widget.count.clamp(1, (durationUs / usPerSecond).ceil());
    return [for (var i = 0; i < n; i++) (durationUs * (i + 0.5) / n).round()];
  }

  Iterable<_Frame> get _all => _sections.expand((s) => s.frames);

  int get _selectedCount => _all.where((f) => f.selected).length;

  void _setAll(bool on) => setState(() {
    for (final f in _all) {
      f.selected = on;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = _all.length;
    final selected = _selectedCount;
    final loading = _done < _sections.length;
    final muted = Brand.of(context).textMuted;
    return Theme(
      data: Brand.editorTheme(context),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.close,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.pickFrames,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                l10n.framesSelectedOf(selected, total),
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: total == 0 ? null : () => _setAll(selected < total),
              child: Text(selected < total ? l10n.selectAll : l10n.deselectAll),
            ),
            const SizedBox(width: 4),
          ],
          bottom: loading
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(28),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.findingFrames(_done + 1, _sections.length),
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
        ),
        body: CustomScrollView(
          slivers: [
            for (final s in _sections) ..._section(l10n, s),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: selected == 0
                  ? null
                  : () => Navigator.pop(context, [
                      for (final s in _sections)
                        if (s.frames.any((f) => f.selected))
                          (
                            video: s.video,
                            times: [
                              for (final f in s.frames)
                                if (f.selected) f.us,
                            ],
                          ),
                    ]),
              icon: const Icon(Icons.download_outlined),
              label: Text(l10n.saveFrames(selected)),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _section(AppLocalizations l10n, _VideoFrames s) {
    final picked = s.frames.where((f) => f.selected).length;
    final all = s.frames.isNotEmpty && picked == s.frames.length;
    final muted = Brand.of(context).textMuted;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 6),
          child: Row(
            children: [
              Icon(Icons.videocam_outlined, size: 18, color: Brand.coral),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.video.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (s.frames.isNotEmpty)
                      Text(
                        l10n.framesSelectedOf(picked, s.frames.length),
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                  ],
                ),
              ),
              if (s.frames.isNotEmpty)
                Checkbox(
                  value: all ? true : (picked == 0 ? false : null),
                  tristate: true,
                  activeColor: Brand.coral,
                  onChanged: (_) => setState(() {
                    for (final f in s.frames) {
                      f.selected = !all;
                    }
                  }),
                ),
            ],
          ),
        ),
      ),
      if (!s.listed)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 80,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: muted),
              ),
            ),
          ),
        )
      else if (s.frames.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(42, 0, 16, 8),
            child: Text(
              l10n.noFramesFound,
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: s.frames.length,
            itemBuilder: (context, i) {
              final f = s.frames[i];
              return _FrameTile(
                frame: f,
                onTap: () => setState(() => f.selected = !f.selected),
              );
            },
          ),
        ),
    ];
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({required this.frame, required this.onTap});

  final _Frame frame;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = frame.selected;
    return Semantics(
      button: true,
      selected: on,
      label: formatPrecise(frame.us),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: on ? 1 : 0.92,
          duration: const Duration(milliseconds: 150),
          child: AnimatedOpacity(
            opacity: on ? 1 : 0.45,
            duration: const Duration(milliseconds: 150),
            child: Container(
              decoration: BoxDecoration(
                color: Brand.of(context).surfaceHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: on ? Brand.coral : Colors.transparent,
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
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: SelectionCheck(selected: on, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The round check in a selectable tile's corner: filled when [selected],
/// an empty ring when not.
class SelectionCheck extends StatelessWidget {
  const SelectionCheck({super.key, required this.selected, this.size = 22});

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: selected ? Brand.coral : Colors.black26,
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: selected
        ? Icon(Icons.check, size: size * 0.65, color: Brand.onCoral)
        : null,
  );
}
