import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/device_storage.dart';
import '../../media/media_library.dart';
import 'preview_dialog.dart';
import 'thumbnail_loader.dart';

/// A file manager for media: browses a folder's photos, videos and sounds
/// in a grid, filtered by kind, and opens each in a preview with tools.
///
/// Opens in the folder browsed last, or Download when that is gone. The
/// listing is read once in the background; the grid then grows a page at a
/// time as it scrolls, and video frames are made only for tiles on screen.
class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

/// Tiles added each time the grid nears its end.
const _pageSize = 60;

enum _State { checking, noAccess, blocked, loading, ready, unreadable }

class _BrowserPageState extends State<BrowserPage> {
  static const _storage = DeviceStorage();

  var _state = _State.checking;
  String? _folder;
  String? _root;
  FolderListing? _listing;
  MediaType? _filter;
  var _shown = _pageSize;

  /// Folders opened before the current one, for the back button.
  final _history = <String>[];

  /// Bumped per listing, so a slow one for a folder left behind is dropped.
  var _generation = 0;

  ThumbnailLoader? _thumbs;
  final _scroll = ScrollController();

  /// Checks again on coming back from the app's settings.
  late final _lifecycle = AppLifecycleListener(
    onResume: () {
      if (_state == _State.blocked) _start(ask: false);
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _start();
  }

  @override
  void dispose() {
    _thumbs?.dispose();
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Gets access, asking for it unless [ask] is false, then opens the
  /// start folder.
  Future<void> _start({bool ask = true}) async {
    var access = await _storage.mediaAccess();
    if (access != MediaAccess.granted && ask) {
      access = await _storage.requestMediaAccess();
    }
    if (!mounted) return;
    if (access != MediaAccess.granted) {
      if (ask) {
        setState(
          () => _state = access == MediaAccess.blocked
              ? _State.blocked
              : _State.noAccess,
        );
      }
      return;
    }
    final tmp = await getTemporaryDirectory();
    if (!mounted) return;
    _thumbs ??= ThumbnailLoader(
      ServicesScope.of(context).media,
      Directory('${tmp.path}/browser_thumbs'),
    );
    _root = await _storage.storageRoot();
    final folder = await _storage.startFolder();
    if (mounted) await _open(folder, remember: false);
  }

  Future<void> _askAgain() async {
    if (_state == _State.blocked) {
      await _storage.openAppSettings();
      return;
    }
    setState(() => _state = _State.checking);
    await _start();
  }

  /// Lists [folder]. [push] keeps the current one for the back button.
  Future<void> _open(
    String folder, {
    bool push = false,
    bool remember = true,
  }) async {
    final generation = ++_generation;
    if (push && _folder != null && _folder != folder) _history.add(_folder!);
    setState(() {
      _folder = folder;
      _state = _State.loading;
      _shown = _pageSize;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (remember) unawaited(_storage.rememberFolder(folder));
    try {
      final listing = await listFolder(folder);
      if (!mounted || generation != _generation) return;
      setState(() {
        _listing = listing;
        _state = _State.ready;
      });
    } on FileSystemException {
      if (!mounted || generation != _generation) return;
      setState(() {
        _listing = null;
        _state = _State.unreadable;
      });
    }
  }

  Future<void> _refresh() async {
    final folder = _folder;
    if (folder == null) return;
    try {
      final listing = await listFolder(folder);
      if (mounted && folder == _folder) setState(() => _listing = listing);
    } on FileSystemException {
      // Keep what is shown.
    }
  }

  Future<void> _chooseFolder() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickDirectory(initialDirectory: _folder);
    if (picked == null || !mounted) return;
    final path = folderPathOf(picked, _root ?? await _storage.storageRoot());
    if (path == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.browserUnreadable)));
      return;
    }
    await _open(path, push: true);
  }

  List<MediaEntry> get _files {
    final all = _listing?.files ?? const <MediaEntry>[];
    final f = _filter;
    return f == null ? all : all.where((e) => e.type == f).toList();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.extentAfter < 900 && _shown < _files.length) {
      setState(() => _shown += _pageSize);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: Brand.editorTheme(context),
      child: PopScope(
        canPop: _history.isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _history.isNotEmpty) _open(_history.removeLast());
        },
        child: Scaffold(
          backgroundColor: Brand.of(context).background,
          appBar: AppBar(
            backgroundColor: Brand.of(context).background,
            titleSpacing: 0,
            title: Text(
              l10n.browserTitle,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: l10n.browserChooseFolder,
                onPressed:
                    _state == _State.checking ||
                        _state == _State.noAccess ||
                        _state == _State.blocked
                    ? null
                    : _chooseFolder,
                icon: const Icon(Icons.drive_folder_upload_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: switch (_state) {
            _State.checking => const SizedBox.shrink(),
            _State.noAccess || _State.blocked => _AccessPrompt(
              blocked: _state == _State.blocked,
              onPressed: _askAgain,
            ),
            _ => _body(l10n),
          },
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l10n) {
    final listing = _listing;
    final files = _files;
    final shown = files.length < _shown ? files.length : _shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Breadcrumbs(
          folder: _folder ?? '',
          root: _root,
          rootLabel: l10n.browserStorageRoot,
          onOpen: (p) => _open(p, push: true),
        ),
        _FilterBar(
          listing: _state == _State.ready ? listing : null,
          selected: _filter,
          onSelected: (f) => setState(() {
            _filter = f;
            _shown = _pageSize;
            if (_scroll.hasClients) _scroll.jumpTo(0);
          }),
        ),
        Expanded(
          child: switch (_state) {
            _State.loading => const Center(child: CircularProgressIndicator()),
            _State.unreadable => _Message(
              icon: Icons.folder_off_outlined,
              title: l10n.browserUnreadable,
              action: FilledButton.tonalIcon(
                onPressed: _chooseFolder,
                icon: const Icon(Icons.drive_folder_upload_outlined),
                label: Text(l10n.browserChooseFolder),
              ),
            ),
            _ => RefreshIndicator(
              onRefresh: _refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (listing != null && listing.folders.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _Folders(
                          folders: listing.folders,
                          onOpen: (p) => _open(p, push: true),
                        ),
                      ),
                    if (files.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _Message(
                          icon: Icons.perm_media_outlined,
                          title: _filter == null
                              ? l10n.browserEmpty
                              : l10n.browserEmptyFilter,
                          hint: _filter == null ? l10n.browserEmptyHint : null,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 24),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 4,
                                crossAxisSpacing: 4,
                              ),
                          itemCount: shown,
                          itemBuilder: (context, i) => _MediaTile(
                            key: ValueKey(files[i].path),
                            entry: files[i],
                            thumbs: _thumbs!,
                            onTap: () => showPreviewDialog(context, files[i]),
                          ),
                        ),
                      ),
                    if (shown < files.length)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          },
        ),
      ],
    );
  }
}

/// The path from the storage root, each part tappable to go there.
class _Breadcrumbs extends StatelessWidget {
  const _Breadcrumbs({
    required this.folder,
    required this.root,
    required this.rootLabel,
    required this.onOpen,
  });

  final String folder;
  final String? root;
  final String rootLabel;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final r = root;
    final underRoot = r != null && (folder == r || folder.startsWith('$r/'));
    final crumbs = <(String label, String path)>[];
    if (underRoot) {
      crumbs.add((rootLabel, r));
      var path = r;
      for (final part in folder.substring(r.length).split('/')) {
        if (part.isEmpty) continue;
        path = '$path/$part';
        crumbs.add((part, path));
      }
    } else {
      var path = '';
      for (final part in folder.split('/')) {
        if (part.isEmpty) continue;
        path = '$path/$part';
        crumbs.add((part, path));
      }
    }
    Widget crumb(int i) {
      final (label, path) = crumbs[i];
      final current = i == crumbs.length - 1;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: current ? null : () => onOpen(path),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (underRoot && path == r) ...[
                Icon(
                  Icons.smartphone,
                  size: 15,
                  color: Brand.of(context).textMuted,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                  color: current
                      ? Brand.of(context).text
                      : Brand.of(context).textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Starts at the left; a long path scrolls to keep the current folder
    // in view.
    return SizedBox(
      height: 40,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  for (var i = 0; i < crumbs.length; i++) ...[
                    if (i > 0)
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: Brand.of(context).textMuted,
                      ),
                    crumb(i),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// All, Images, Videos and Audio, each with how many files it has.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.listing,
    required this.selected,
    required this.onSelected,
  });

  final FolderListing? listing;
  final MediaType? selected;
  final ValueChanged<MediaType?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget chip(MediaType? type, String label, IconData icon, Color color) {
      final count = listing?.count(type);
      final on = selected == type;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          selected: on,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          labelPadding: const EdgeInsets.only(left: 2, right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          onSelected: (_) => onSelected(type),
          avatar: Icon(icon, size: 16, color: on ? Brand.onCoral : color),
          label: Text(count == null ? label : '$label $count'),
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: on ? Brand.onCoral : Brand.of(context).text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          selectedColor: Brand.coral,
          backgroundColor: Brand.of(context).surfaceHigh,
          side: BorderSide.none,
          shape: const StadiumBorder(),
        ),
      );
    }

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 8),
        children: [
          chip(null, l10n.browserAll, Icons.apps, Brand.of(context).text),
          chip(
            MediaType.image,
            l10n.browserImages,
            mediaTypeIcon(MediaType.image),
            mediaTypeColor(MediaType.image),
          ),
          chip(
            MediaType.video,
            l10n.browserVideos,
            mediaTypeIcon(MediaType.video),
            mediaTypeColor(MediaType.video),
          ),
          chip(
            MediaType.audio,
            l10n.browserAudio,
            mediaTypeIcon(MediaType.audio),
            mediaTypeColor(MediaType.audio),
          ),
        ],
      ),
    );
  }
}

/// Subfolders, in a row above the grid.
class _Folders extends StatelessWidget {
  const _Folders({required this.folders, required this.onOpen});

  final List<String> folders;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      itemCount: folders.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, i) {
        final path = folders[i];
        return Material(
          color: Brand.of(context).surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onOpen(path),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.folder, size: 20, color: Brand.lavender),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      path.substring(path.lastIndexOf('/') + 1),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// One file in the grid: its picture, or for a sound its name on a wave
/// motif, with the kind in a chip at the top left.
class _MediaTile extends StatefulWidget {
  const _MediaTile({
    super.key,
    required this.entry,
    required this.thumbs,
    required this.onTap,
  });

  final MediaEntry entry;
  final ThumbnailLoader thumbs;
  final VoidCallback onTap;

  @override
  State<_MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<_MediaTile> {
  File? _frame;

  @override
  void initState() {
    super.initState();
    if (widget.entry.type == MediaType.video) {
      _frame = widget.thumbs.cached(widget.entry);
      if (_frame == null) {
        widget.thumbs.load(widget.entry).then((f) {
          if (mounted && f != null) setState(() => _frame = f);
        });
      }
    }
  }

  @override
  void dispose() {
    if (_frame == null) widget.thumbs.cancel(widget.entry);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      button: true,
      label: e.name,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Material(
          color: Brand.of(context).surfaceHigh,
          child: InkWell(
            onTap: widget.onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                switch (e.type) {
                  MediaType.image => Image(
                    image: ResizeImage(
                      FileImage(File(e.path)),
                      width: (140 * dpr).round(),
                      policy: ResizeImagePolicy.fit,
                    ),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    frameBuilder: _fadeIn,
                    errorBuilder: (_, _, _) => _placeholder(e.type),
                  ),
                  MediaType.video =>
                    _frame == null
                        ? _placeholder(e.type)
                        : Image.file(
                            _frame!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            frameBuilder: _fadeIn,
                            errorBuilder: (_, _, _) => _placeholder(e.type),
                          ),
                  MediaType.audio => _AudioFace(entry: e),
                },
                if (e.type != MediaType.audio)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black87],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 14, 6, 5),
                        child: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(left: 5, top: 5, child: MediaTypeChip(type: e.type)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _fadeIn(
    BuildContext context,
    Widget child,
    int? frame,
    bool sync,
  ) => sync
      ? child
      : AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 200),
          child: child,
        );

  static Widget _placeholder(MediaType type) => Center(
    child: Icon(
      mediaTypeIcon(type),
      size: 28,
      color: mediaTypeColor(type).withValues(alpha: 0.35),
    ),
  );
}

/// A sound's tile: its name over soft bars in the audio colour.
class _AudioFace extends StatelessWidget {
  const _AudioFace({required this.entry});

  final MediaEntry entry;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(
            Brand.teal.withValues(alpha: 0.28),
            Brand.of(context).surfaceHigh,
          ),
          Brand.of(context).surfaceHigh,
        ],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 30, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: Icon(
                Icons.graphic_eq,
                size: 36,
                color: Brand.teal.withValues(alpha: 0.7),
              ),
            ),
          ),
          Text(
            entry.stem,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: Brand.of(context).text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            entry.name.substring(entry.stem.length + 1).toUpperCase(),
            style: TextStyle(fontSize: 9, color: Brand.of(context).textMuted),
          ),
        ],
      ),
    ),
  );
}

class _AccessPrompt extends StatelessWidget {
  const _AccessPrompt({required this.blocked, required this.onPressed});

  final bool blocked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Message(
      icon: Icons.perm_media_outlined,
      title: l10n.browserAccessTitle,
      hint: blocked ? l10n.browserAccessBlocked : l10n.browserAccessHint,
      action: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(blocked ? Icons.settings_outlined : Icons.lock_open),
        label: Text(
          blocked ? l10n.browserOpenSettings : l10n.browserAllowAccess,
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Brand.of(context).surfaceHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: Brand.of(context).textMuted),
          ),
          const SizedBox(height: 16),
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
              style: TextStyle(color: Brand.of(context).textMuted),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    ),
  );
}
