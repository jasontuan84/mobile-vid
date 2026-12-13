import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../data/project_store.dart';
import '../../domain/project.dart';
import '../../domain/tags.dart';
import '../../l10n/generated/app_localizations.dart';
import '../browser/browser_page.dart';
import '../editor/editor_page.dart';
import '../editor/widgets/format.dart';
import '../settings/settings_page.dart';
import 'project_actions.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

/// Between a project's cover and its name.
const _cardGap = 8.0;

/// Projects load a page at a time as the list scrolls.
const _pageSize = 20;

class _HomePageState extends State<HomePage> {
  /// Every project id, last edited first; null while reading them.
  List<String>? _ids;
  final _loaded = <ProjectSummary>[];
  var _loadingMore = false;

  /// Bumped on reload, so a page still loading for the old list is dropped.
  var _generation = 0;

  /// All projects, whatever the search.
  var _total = 0;

  /// Search words and the tag filter.
  final _search = TextEditingController();
  Timer? _debounce;
  String? _tag;
  var _tags = const <({String tag, int count})>[];

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _reload);
    setState(() {}); // The clear button.
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    _tag = null;
    _reload();
  }

  void _pickTag(String? tag) {
    _tag = tag;
    _reload();
  }

  final _scaffold = GlobalKey<ScaffoldState>();

  /// A card: a 9:16 cover over the name and the edit date, which grow
  /// with the system font size.
  static double _cardHeight(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 32 - 12) / 2;
    final text = MediaQuery.textScalerOf(context);
    return width * 16 / 9 + _cardGap + text.scale(20) + text.scale(16) + 2;
  }

  bool get _filtering => _search.text.trim().isNotEmpty || _tag != null;

  void _openFilters() => _scaffold.currentState?.openEndDrawer();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ids == null && _generation == 0) _reload();
  }

  Future<void> _reload() async {
    final gen = ++_generation;
    final store = ServicesScope.of(context).store;
    final total = (await store.ids()).length;
    final tags = await store.allTags();
    // A tag no project carries any more stops filtering.
    final tag = _tag != null && tags.any((t) => sameTag(t.tag, _tag!))
        ? _tag
        : null;
    final ids = await store.ids(query: _search.text, tag: tag);
    final first = await _page(store, ids.take(_pageSize));
    if (!mounted || gen != _generation) return;
    setState(() {
      _total = total;
      _tags = tags;
      _tag = tag;
      _ids = ids;
      _loaded
        ..clear()
        ..addAll(first);
    });
  }

  /// Loads the next page once the list scrolls near its end.
  Future<void> _loadMore() async {
    final ids = _ids;
    if (_loadingMore || ids == null || _loaded.length >= ids.length) return;
    _loadingMore = true;
    final gen = _generation;
    final store = ServicesScope.of(context).store;
    final next = await _page(store, ids.skip(_loaded.length).take(_pageSize));
    _loadingMore = false;
    if (!mounted || gen != _generation) return;
    setState(() => _loaded.addAll(next));
  }

  Future<List<ProjectSummary>> _page(
    ProjectStore store,
    Iterable<String> ids,
  ) async {
    final page = await store.summaries(ids);
    // Covers are rewritten in place; drop stale copies from the cache.
    for (final p in page) {
      if (p.thumbnail != null) await coverImage(p.thumbnail!).evict();
    }
    return page;
  }

  Future<void> _open(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorPage(projectId: project.id),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _newProject() async {
    final l10n = AppLocalizations.of(context);
    final project = await ServicesScope.of(context).store
        .create(l10n.untitledProject);
    if (mounted) await _open(project);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      key: _scaffold,
      endDrawer: _FilterDrawer(
        search: _search,
        onSearch: _onSearch,
        tags: _tags,
        tag: _tag,
        onTag: _pickTag,
        found: _ids?.length ?? 0,
        onClear: _clearSearch,
      ),
      body: Builder(
        builder: (context) {
          final ids = _ids;
          final projects = _loaded;
          final more = ids != null && projects.length < ids.length;
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                floating: true,
                title: Text(
                  l10n.appTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                actions: [
                  if (Platform.isAndroid)
                    IconButton(
                      tooltip: l10n.browseFiles,
                      icon: const Icon(Icons.folder_open_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const BrowserPage(),
                        ),
                      ),
                    ),
                  if (_total > 0)
                    IconButton(
                      tooltip: l10n.filterProjects,
                      onPressed: _openFilters,
                      icon: Badge(
                        isLabelVisible: _filtering,
                        smallSize: 8,
                        child: const Icon(Icons.filter_list),
                      ),
                    ),
                  IconButton(
                    tooltip: l10n.settings,
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsPage(),
                      ),
                    ),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  child: _NewProjectButton(onPressed: _newProject),
                ),
              ),
              if (ids == null)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_total == 0)
                SliverFillRemaining(hasScrollBody: false, child: _EmptyState())
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            l10n.projectsCount(ids.length),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        // What filters the list, each removable.
                        if (_search.text.trim().isNotEmpty)
                          InputChip(
                            label: Text('“${_search.text.trim()}”'),
                            visualDensity: VisualDensity.compact,
                            onPressed: _openFilters,
                            onDeleted: () {
                              _search.clear();
                              _reload();
                            },
                          ),
                        if (_tag != null)
                          InputChip(
                            label: Text('#$_tag'),
                            visualDensity: VisualDensity.compact,
                            onPressed: _openFilters,
                            onDeleted: () => _pickTag(null),
                          ),
                      ],
                    ),
                  ),
                ),
                if (ids.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 40,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.noMatches,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            onPressed: _clearSearch,
                            child: Text(l10n.clearSearch),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 12,
                        mainAxisExtent: _cardHeight(context),
                      ),
                      itemCount: projects.length,
                      itemBuilder: (context, i) {
                        if (more && i >= projects.length - 6) {
                          // After this frame: it calls setState.
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => _loadMore(),
                          );
                        }
                        return _ProjectCard(
                          summary: projects[i],
                          onTap: () => _open(projects[i].project),
                          onLongPress: () async {
                            final changed = await showProjectActions(
                              context,
                              projects[i].project,
                            );
                            if (changed) _reload();
                          },
                        );
                      },
                    ),
                  ),
                  if (more)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Center(
                          child: SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _NewProjectButton extends StatelessWidget {
  const _NewProjectButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: ui.Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 88,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: scheme.onPrimary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.add, size: 30, color: scheme.primary),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.newProject,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: scheme.onPrimary,
                        ),
                      ),
                      Text(
                        l10n.newProjectSubtitle,
                        style: TextStyle(fontSize: 14, color: scheme.onPrimary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.summary,
    required this.onTap,
    required this.onLongPress,
  });

  final ProjectSummary summary;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = summary.project;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The cover takes what the name and date leave, so a large
          // system font shrinks it a little instead of overflowing.
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              // Drawn over the cover, so it frames bright and dark ones
              // alike.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              clipBehavior: ui.Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The cover fills the card, cropped rather than
                  // stretched.
                  if (summary.thumbnail == null)
                    Icon(
                      Icons.movie_outlined,
                      size: 40,
                      color: theme.colorScheme.onSurfaceVariant,
                    )
                  else
                    Image(
                      image: coverImage(summary.thumbnail!),
                      fit: BoxFit.cover,
                    ),
                  // Aspect and length, side by side at the bottom left.
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        _Badge(
                          icon: p.aspect.ratio < 1
                              ? Icons.crop_portrait
                              : p.aspect.ratio > 1
                              ? Icons.crop_landscape
                              : Icons.crop_square,
                          text: p.aspect.label,
                          semantic: l10n.aspectRatio,
                        ),
                        _Badge(
                          icon: Icons.schedule,
                          text: formatClock(p.durationUs),
                          semantic: l10n.duration,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: _cardGap),
          Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            editedAgo(l10n, p.updatedAt),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A small chip over the cover: an icon and a short value.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.text,
    required this.semantic,
  });

  final IconData icon;
  final String text;
  final String semantic;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$semantic $text',
    excludeSemantics: true,
    child: Container(
      height: 16,
      padding: const EdgeInsets.only(left: 4, right: 5),
      decoration: BoxDecoration(
        color: const Color(0xCC0F1222),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Icon(icon, size: 10, color: Colors.white70),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              height: 1,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.video_library_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(l10n.noProjects, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            l10n.noProjectsHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows a modal spinner with [message] while [task] runs. Returns the
/// task's result, or null if it threw.
Future<T?> runWithProgress<T>(
  BuildContext context,
  String message,
  Future<T> Function() task, {
  ValueListenable<double>? progress,
}) async {
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: progress == null
            ? Row(
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(),
                  ),
                  const SizedBox(width: 20),
                  Expanded(child: Text(message)),
                ],
              )
            : ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (context, p, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(message)),
                        Text('${(p * 100).round()}%'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: p),
                  ],
                ),
              ),
      ),
    ),
  );
  try {
    return await task();
  } on Object {
    return null;
  } finally {
    navigator.pop();
  }
}

/// A project cover, decoded at card size rather than full size.
ImageProvider coverImage(File file) =>
    ResizeImage(FileImage(file), width: 480, policy: ResizeImagePolicy.fit);

/// Search and tag filter, slid in from the right so the list keeps the
/// screen. Filters apply as they change; the button closes the panel.
class _FilterDrawer extends StatelessWidget {
  const _FilterDrawer({
    required this.search,
    required this.onSearch,
    required this.tags,
    required this.tag,
    required this.onTag,
    required this.found,
    required this.onClear,
  });

  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final List<({String tag, int count})> tags;
  final String? tag;
  final ValueChanged<String?> onTag;
  final int found;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filtering = search.text.trim().isNotEmpty || tag != null;
    final section = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.filterProjects,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (filtering)
                    TextButton(
                      onPressed: onClear,
                      child: Text(l10n.clearFilters),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  TextField(
                    controller: search,
                    onChanged: onSearch,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: l10n.searchProjects,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: l10n.clearSearch,
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                search.clear();
                                onSearch('');
                              },
                            ),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(l10n.tags, style: section),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in tags)
                          FilterChip(
                            label: Text('#${t.tag} · ${t.count}'),
                            selected: tag != null && sameTag(tag!, t.tag),
                            onSelected: (on) => onTag(on ? t.tag : null),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.showProjects(found)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
