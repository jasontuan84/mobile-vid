import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/brand.dart';
import '../../data/library_client.dart';
import '../../l10n/generated/app_localizations.dart';
import '../editor/widgets/format.dart';
import '../settings/library_settings.dart';

/// Opens the online library. Pops with the path of the file downloaded
/// for the project, or null.
Future<String?> openLibrary(BuildContext context) =>
    Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const LibraryScreen()));

/// Searches the library's videos and sounds, one kind at a time, filtered
/// by tags; a tap opens an item to preview and download it.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late LibraryClient _client;
  String? _clientUrl;
  Directory? _cacheDir;

  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  var _kind = LibraryKind.video;
  var _sort = LibrarySort.newest;
  final _tags = <String>{};
  List<LibraryTag> _allTags = const [];

  final _items = <LibraryItem>[];
  String? _cursor;
  var _total = 0;
  var _loading = false;
  var _hasMore = true;
  LibraryException? _error;

  /// Bumped per query, so answers to an older one are dropped.
  var _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final url = SettingsScope.of(context).settings.effectiveLibraryUrl;
    if (url == _clientUrl) return;
    if (_clientUrl != null) _client.close();
    _clientUrl = url;
    _client = LibraryClient(url);
    _reload();
    _loadTags();
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _more();
    });
    getApplicationCacheDirectory().then(
      (d) => setState(() => _cacheDir = Directory('${d.path}/library')),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    _client.close();
    super.dispose();
  }

  Future<void> _loadTags() async {
    try {
      final tags = await _client.tags();
      if (mounted) setState(() => _allTags = tags);
    } on LibraryException {
      // The tag row stays empty; the list shows the error.
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _cursor = null;
      _hasMore = true;
      _error = null;
      _total = 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _more(fresh: true);
  }

  Future<void> _more({bool fresh = false}) async {
    if ((_loading && !fresh) || !_hasMore || _error != null) return;
    final generation = fresh ? ++_generation : _generation;
    setState(() => _loading = true);
    try {
      final page = await _client.list(
        query: _search.text,
        kind: _kind,
        tags: _tags.toList(),
        sort: _sort,
        cursor: _cursor,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _total = page.total;
      });
    } on LibraryException catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(LibraryItem item) async {
    final cache = _cacheDir;
    if (cache == null) return;
    final file = await showModalBottomSheet<File>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: Brand.of(context).surface,
      builder: (_) => _ItemSheet(item: item, client: _client, cacheDir: cache),
    );
    if (file != null && mounted) Navigator.pop(context, file.path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brand = Brand.of(context);
    return Theme(
      data: Brand.editorTheme(context),
      child: Scaffold(
        backgroundColor: brand.background,
        appBar: AppBar(
          backgroundColor: brand.background,
          titleSpacing: 0,
          title: Text(
            l10n.libraryTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            PopupMenuButton<LibrarySort>(
              tooltip: l10n.librarySort,
              icon: const Icon(Icons.sort),
              initialValue: _sort,
              onSelected: (s) {
                setState(() => _sort = s);
                _reload();
              },
              itemBuilder: (_) => [
                for (final s in LibrarySort.values)
                  CheckedPopupMenuItem(
                    value: s,
                    checked: s == _sort,
                    child: Text(_sortLabel(l10n, s)),
                  ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SearchBar(
                controller: _search,
                hintText: l10n.librarySearch,
                elevation: const WidgetStatePropertyAll(0),
                backgroundColor: WidgetStatePropertyAll(brand.surfaceHigh),
                leading: const Icon(Icons.search),
                onChanged: _onSearch,
                onSubmitted: (_) => _reload(),
                trailing: [
                  ListenableBuilder(
                    listenable: _search,
                    builder: (_, _) => _search.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: l10n.cancel,
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              _reload();
                            },
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<LibraryKind>(
                segments: [
                  ButtonSegment(
                    value: LibraryKind.video,
                    icon: const Icon(Icons.videocam_outlined),
                    label: Text(l10n.browserVideos),
                  ),
                  ButtonSegment(
                    value: LibraryKind.audio,
                    icon: const Icon(Icons.music_note_outlined),
                    label: Text(l10n.browserAudio),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (s) {
                  setState(() => _kind = s.first);
                  _reload();
                },
              ),
            ),
            if (_allTags.isNotEmpty)
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  children: [
                    for (final t in _allTags)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text('#${t.name}'),
                          selected: _tags.contains(t.slug),
                          selectedColor: _tagColor(t)?.withValues(alpha: 0.3),
                          visualDensity: VisualDensity.compact,
                          onSelected: (on) {
                            setState(
                              () =>
                                  on ? _tags.add(t.slug) : _tags.remove(t.slug),
                            );
                            _reload();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            if (_items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                child: Text(
                  l10n.libraryResults(_total),
                  style: TextStyle(fontSize: 12, color: brand.textMuted),
                ),
              ),
            Expanded(child: _body(l10n)),
          ],
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l10n) {
    final error = _error;
    if (error != null && _items.isEmpty) {
      return _Message(
        icon: error.offline ? Icons.cloud_off_outlined : Icons.error_outline,
        title: l10n.libraryOffline,
        hint: l10n.libraryOfflineHint,
        actions: [
          FilledButton.tonalIcon(
            onPressed: () {
              setState(() => _error = null);
              _reload();
              _loadTags();
            },
            icon: const Icon(Icons.refresh),
            label: Text(l10n.libraryRetry),
          ),
          TextButton(
            onPressed: () => editLibraryAddress(context),
            child: Text(l10n.libraryAddress),
          ),
        ],
      );
    }
    if (_items.isEmpty && _loading) return _Skeleton(kind: _kind);
    if (_items.isEmpty) {
      final filtered = _search.text.isNotEmpty || _tags.isNotEmpty;
      return _Message(
        icon: Icons.video_library_outlined,
        title: filtered ? l10n.libraryNoMatch : l10n.libraryEmpty,
        hint: filtered ? l10n.libraryNoMatchHint : null,
      );
    }
    final footer = _hasMore
        ? const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          )
        : const SizedBox(height: 24);
    return RefreshIndicator(
      onRefresh: _reload,
      child: _kind == LibraryKind.video
          ? CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.15,
                        ),
                    itemCount: _items.length,
                    itemBuilder: (_, i) => _VideoTile(
                      item: _items[i],
                      downloaded: _isCached(_items[i]),
                      onTap: () => _open(_items[i]),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: footer),
              ],
            )
          : ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              itemCount: _items.length + 1,
              itemBuilder: (_, i) => i == _items.length
                  ? footer
                  : _AudioTile(
                      item: _items[i],
                      downloaded: _isCached(_items[i]),
                      onTap: () => _open(_items[i]),
                    ),
            ),
    );
  }

  bool _isCached(LibraryItem item) {
    final dir = _cacheDir;
    return dir != null && LibraryClient.cachedFile(dir, item).existsSync();
  }

  static String _sortLabel(AppLocalizations l10n, LibrarySort s) => switch (s) {
    LibrarySort.newest => l10n.librarySortNewest,
    LibrarySort.popular => l10n.librarySortPopular,
    LibrarySort.title => l10n.librarySortTitle,
    LibrarySort.duration => l10n.librarySortDuration,
  };
}

Color? _tagColor(LibraryTag t) {
  final c = t.color;
  if (c == null || c.length != 7) return null;
  final v = int.tryParse(c.substring(1), radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

class _VideoTile extends StatelessWidget {
  const _VideoTile({
    required this.item,
    required this.downloaded,
    required this.onTap,
  });

  final LibraryItem item;
  final bool downloaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final cover = item.coverSmallUrl;
    return Semantics(
      button: true,
      label: item.title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: brand.surfaceHigh),
                    if (cover != null)
                      Image.network(
                        cover.toString(),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        frameBuilder: (_, child, frame, sync) => sync
                            ? child
                            : AnimatedOpacity(
                                opacity: frame == null ? 0 : 1,
                                duration: const Duration(milliseconds: 200),
                                child: child,
                              ),
                      ),
                    if (item.durationMs != null)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: _Badge(
                          text: formatClock(item.durationMs! * 1000),
                        ),
                      ),
                    if (downloaded)
                      const Positioned(
                        left: 6,
                        top: 6,
                        child: _DownloadedMark(),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              item.tags.map((t) => '#${t.name}').join(' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: brand.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  const _AudioTile({
    required this.item,
    required this.downloaded,
    required this.onTap,
  });

  final LibraryItem item;
  final bool downloaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: brand.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Brand.teal.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: item.coverSmallUrl != null
                      ? Image.network(
                          item.coverSmallUrl.toString(),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.music_note, color: Brand.teal),
                        )
                      : const Icon(Icons.music_note, color: Brand.teal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 18,
                        child: _Wave(peaks: item.waveform ?? const []),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.tags.map((t) => '#${t.name}').join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: brand.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.durationMs == null
                          ? ''
                          : formatClock(item.durationMs! * 1000),
                      style: TextStyle(
                        fontSize: 12,
                        color: brand.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (downloaded) ...[
                      const SizedBox(height: 6),
                      const _DownloadedMark(),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The item's preview, details and the download button.
class _ItemSheet extends StatefulWidget {
  const _ItemSheet({
    required this.item,
    required this.client,
    required this.cacheDir,
  });

  final LibraryItem item;
  final LibraryClient client;
  final Directory cacheDir;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  LibraryItem get item => widget.item;

  VideoPlayerController? _video;
  AudioPlayer? _audio;
  var _audioPlaying = false;
  var _videoFailed = false;

  LibraryDownload? _task;
  double? _progress;
  var _failed = false;
  late bool _cached = LibraryClient.cachedFile(
    widget.cacheDir,
    item,
  ).existsSync();

  @override
  void initState() {
    super.initState();
    if (item.kind == LibraryKind.video) {
      _video = VideoPlayerController.networkUrl(item.previewUrl)
        ..addListener(_changed)
        ..initialize().catchError((Object _) {
          if (mounted) setState(() => _videoFailed = true);
        });
    } else {
      _audio = AudioPlayer()
        ..onPlayerStateChanged.listen((s) {
          if (mounted) setState(() => _audioPlaying = s == PlayerState.playing);
        });
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _task?.cancel();
    _video?.dispose();
    _audio?.dispose();
    super.dispose();
  }

  Future<void> _toggleAudio() async {
    final a = _audio!;
    if (_audioPlaying) {
      await a.pause();
    } else if (a.source == null) {
      await a.play(UrlSource(item.previewUrl.toString()));
    } else {
      await a.resume();
    }
  }

  Future<void> _download() async {
    _video?.pause();
    _audio?.pause();
    final task = LibraryDownload();
    setState(() {
      _task = task;
      _progress = 0;
      _failed = false;
    });
    try {
      final file = await widget.client.download(
        item,
        widget.cacheDir,
        task: task,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context, file);
    } on LibraryException {
      if (mounted && !task.cancelled) setState(() => _failed = true);
    } finally {
      if (mounted) {
        setState(() {
          _task = null;
          _progress = null;
          _cached = LibraryClient.cachedFile(
            widget.cacheDir,
            item,
          ).existsSync();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brand = Brand.of(context);
    final size = MediaQuery.sizeOf(context);
    final details = [
      if (item.durationMs != null) formatClock(item.durationMs! * 1000),
      if (item.width != null && item.height != null)
        '${item.width}×${item.height}',
      formatBytes(item.size),
      l10n.libraryDownloads(item.downloads),
    ].join('  ·  ');
    final progress = _progress;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: size.height * 0.9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: item.kind == LibraryKind.video
                  ? _videoPreview()
                  : _audioPreview(),
            ),
            const SizedBox(height: 16),
            Text(
              item.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              details,
              style: TextStyle(fontSize: 13, color: brand.textMuted),
            ),
            if (item.tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in item.tags)
                    Chip(
                      label: Text('#${t.name}'),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: _tagColor(t)?.withValues(alpha: 0.2),
                      side: BorderSide.none,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            if (progress != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.libraryDownloading((progress * 100).round()),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _task?.cancel(),
                        child: Text(l10n.cancel),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: progress > 0 ? progress : null,
                    ),
                  ),
                ],
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _download,
                icon: Icon(
                  _cached ? Icons.add_circle_outline : Icons.download_rounded,
                ),
                label: Text(
                  _cached
                      ? l10n.libraryAdd
                      : l10n.libraryDownloadAdd(formatBytes(item.size)),
                ),
              ),
            if (_failed) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.error_outline, size: 18, color: Brand.coral),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.libraryDownloadFailed,
                      style: const TextStyle(color: Brand.coral, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              l10n.addedAtPlayhead,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: brand.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _videoPreview() {
    final v = _video!;
    final value = v.value;
    final ready = value.isInitialized;
    return AspectRatio(
      aspectRatio: ready ? value.aspectRatio : 16 / 9,
      child: GestureDetector(
        onTap: ready ? () => value.isPlaying ? v.pause() : v.play() : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            if (ready)
              VideoPlayer(v)
            else if (item.coverUrl != null)
              Image.network(item.coverUrl.toString(), fit: BoxFit.cover),
            if (_videoFailed)
              const Center(child: Icon(Icons.block, color: Colors.white54))
            else if (!value.isPlaying)
              Center(
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: ready
                      ? const Icon(
                          Icons.play_arrow_rounded,
                          size: 38,
                          color: Colors.white,
                        )
                      : const Padding(
                          padding: EdgeInsets.all(18),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            if (ready)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  v,
                  allowScrubbing: true,
                  colors: const VideoProgressColors(playedColor: Brand.coral),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _audioPreview() => Container(
    height: 140,
    color: Brand.teal.withValues(alpha: 0.12),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        IconButton.filled(
          iconSize: 32,
          style: IconButton.styleFrom(
            backgroundColor: Brand.teal,
            foregroundColor: Colors.black,
          ),
          onPressed: _toggleAudio,
          icon: Icon(
            _audioPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: SizedBox(
            height: 64,
            child: _Wave(peaks: item.waveform ?? const []),
          ),
        ),
      ],
    ),
  );
}

/// Bars of a sound's peaks in teal.
class _Wave extends StatelessWidget {
  const _Wave({required this.peaks});

  final List<int> peaks;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _WavePainter(peaks), size: Size.infinite);
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.peaks);

  final List<int> peaks;

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty) return;
    final paint = Paint()..color = Brand.teal.withValues(alpha: 0.8);
    // About one bar per 4 px, sampling the peaks to fit.
    final bars = math.max(1, (size.width / 4).floor());
    final w = size.width / bars;
    for (var i = 0; i < bars; i++) {
      final p = peaks[(i * peaks.length / bars).floor()] / 255;
      final h = math.max(2.0, p * size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * w, (size.height - h) / 2, w * 0.6, h),
          const Radius.circular(1),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.peaks != peaks;
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        color: Colors.white,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _DownloadedMark extends StatelessWidget {
  const _DownloadedMark();

  @override
  Widget build(BuildContext context) => Tooltip(
    message: AppLocalizations.of(context).libraryDownloaded,
    child: const CircleAvatar(
      radius: 10,
      backgroundColor: Brand.teal,
      child: Icon(Icons.download_done, size: 13, color: Colors.black),
    ),
  );
}

/// Grey shapes where the first page will be.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.kind});

  final LibraryKind kind;

  @override
  Widget build(BuildContext context) {
    final c = Brand.of(context).surfaceHigh;
    Widget box(double h, [double? w]) => Container(
      height: h,
      width: w,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(10),
      ),
    );
    if (kind == LibraryKind.audio) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          for (var i = 0; i < 8; i++)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: box(72)),
        ],
      );
    }
    return GridView.count(
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: [
        for (var i = 0; i < 6; i++)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(aspectRatio: 16 / 9, child: box(0)),
              const SizedBox(height: 8),
              box(12, 120),
            ],
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.hint,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? hint;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: brand.textMuted),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(color: brand.textMuted),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
