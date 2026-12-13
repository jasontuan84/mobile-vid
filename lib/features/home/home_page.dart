import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../data/project_store.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../editor/editor_page.dart';
import '../editor/widgets/format.dart';
import '../settings/settings_page.dart';
import 'project_actions.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<List<ProjectSummary>>? _projects;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _projects ??= _load();
  }

  Future<List<ProjectSummary>> _load() async {
    final list = await ServicesScope.of(context).store.list();
    // Thumbnails are rewritten in place; drop stale copies from the cache.
    for (final p in list) {
      if (p.thumbnail != null) await FileImage(p.thumbnail!).evict();
    }
    return list;
  }

  void _reload() {
    setState(() {
      _projects = _load();
    });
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
      body: FutureBuilder<List<ProjectSummary>>(
        future: _projects,
        builder: (context, snapshot) {
          final projects = snapshot.data ?? const <ProjectSummary>[];
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                floating: true,
                title: Text(
                  l10n.appTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                actions: [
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
              if (snapshot.connectionState != ConnectionState.done)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (projects.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _EmptyState())
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      l10n.projectsCount(projects.length),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.78,
                        ),
                    itemCount: projects.length,
                    itemBuilder: (context, i) => _ProjectCard(
                      summary: projects[i],
                      onTap: () => _open(projects[i].project),
                      onLongPress: () async {
                        final changed = await showProjectActions(
                          context,
                          projects[i].project,
                        );
                        if (changed) _reload();
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    child: Text(
                      l10n.projectHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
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
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: ui.Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: p.aspect.ratio,
                      child: summary.thumbnail == null
                          ? Icon(
                              Icons.movie_outlined,
                              size: 40,
                              color: theme.colorScheme.onSurfaceVariant,
                            )
                          : Image(
                              image: FileImage(summary.thumbnail!),
                              fit: BoxFit.cover,
                            ),
                    ),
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
          const SizedBox(height: 8),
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
