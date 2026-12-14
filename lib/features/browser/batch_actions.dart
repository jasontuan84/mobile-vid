import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';
import '../../l10n/generated/app_localizations.dart';

/// A file a batch could not do, and why.
typedef BatchError = ({String name, String reason});

/// How a batch went.
class BatchResult {
  BatchResult({
    required this.done,
    required this.errors,
    required this.stopped,
  });

  final int done;
  final List<BatchError> errors;

  /// Stopped by the person before the end.
  final bool stopped;
}

/// Runs [task] on each of [items] in turn, under a dialog showing the
/// overall progress, the file at work and a Stop button. Stop, or Back,
/// lets the file at work finish and skips the rest. A failed item does
/// not stop the batch: [reasonOf] says why it failed, for the summary.
Future<BatchResult> runBatch<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T item) nameOf,
  required Future<void> Function(T item) task,
  required String Function(Object error) reasonOf,
}) async {
  final result = await showDialog<BatchResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BatchDialog<T>(
      title: title,
      items: items,
      nameOf: nameOf,
      task: task,
      reasonOf: reasonOf,
    ),
  );
  return result ?? BatchResult(done: 0, errors: const [], stopped: true);
}

class _BatchDialog<T> extends StatefulWidget {
  const _BatchDialog({
    required this.title,
    required this.items,
    required this.nameOf,
    required this.task,
    required this.reasonOf,
  });

  final String title;
  final List<T> items;
  final String Function(T) nameOf;
  final Future<void> Function(T) task;
  final String Function(Object) reasonOf;

  @override
  State<_BatchDialog<T>> createState() => _BatchDialogState<T>();
}

class _BatchDialogState<T> extends State<_BatchDialog<T>> {
  var _index = 0;
  var _stopping = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final errors = <BatchError>[];
    var done = 0;
    for (final item in widget.items) {
      if (_stopping || !mounted) break;
      try {
        await widget.task(item);
        done++;
      } on Object catch (e) {
        errors.add((name: widget.nameOf(item), reason: widget.reasonOf(e)));
      }
      if (mounted) setState(() => _index++);
    }
    if (!mounted) return;
    HapticFeedback.lightImpact();
    Navigator.pop(
      context,
      BatchResult(
        done: done,
        errors: errors,
        stopped: _index < widget.items.length,
      ),
    );
  }

  void _stop() => setState(() => _stopping = true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = widget.items.length;
    final current = _index < total ? widget.nameOf(widget.items[_index]) : '';
    final muted = Brand.of(context).textMuted;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stop();
      },
      child: AlertDialog(
        backgroundColor: Brand.of(context).surface,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${(_index + 1).clamp(1, total)} / $total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: total == 0 ? 1 : _index / total),
                duration: const Duration(milliseconds: 250),
                builder: (_, v, _) =>
                    LinearProgressIndicator(minHeight: 6, value: v),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _stopping ? l10n.batchStopping : current,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _stopping ? null : _stop,
            child: Text(l10n.batchStop),
          ),
        ],
      ),
    );
  }
}

/// Tells how [result] went in a snack bar: [success] for what was done,
/// then whether it was stopped and how many failed, with the failures a
/// tap away. With no failures, [action] may offer a next step.
void showBatchSummary(
  BuildContext context,
  BatchResult result, {
  required String success,
  SnackBarAction? action,
}) {
  final l10n = AppLocalizations.of(context);
  final text = [
    success,
    if (result.stopped) l10n.batchStopped,
    if (result.errors.isNotEmpty) l10n.batchFailed(result.errors.length),
  ].join(' · ');
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  // Outlives a dialog [context] may belong to.
  final navigator = Navigator.of(context, rootNavigator: true);
  messenger.showSnackBar(
    SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      action: result.errors.isEmpty
          ? action
          : SnackBarAction(
              label: l10n.batchDetails,
              onPressed: () => _showErrors(navigator.context, result.errors),
            ),
    ),
  );
}

void _showErrors(BuildContext context, List<BatchError> errors) {
  final l10n = AppLocalizations.of(context);
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Brand.of(context).surface,
      title: Text(l10n.batchErrorsTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final e in errors)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.error_outline, color: Brand.coral),
                title: Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(e.reason),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}

/// One button of [SelectionActionBar].
class BarAction {
  const BarAction({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String tooltip;

  /// Null greys the button out.
  final VoidCallback? onPressed;
  final Color? color;

  /// A small count on the icon, such as how many videos it applies to.
  final int? badge;
}

/// The bar along the bottom while files are selected: [fileActions] for
/// any file, a divider, then [videoActions] for the videos among them.
class SelectionActionBar extends StatelessWidget {
  const SelectionActionBar({
    super.key,
    required this.fileActions,
    required this.videoActions,
  });

  final List<BarAction> fileActions;
  final List<BarAction> videoActions;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return Material(
      color: brand.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (final a in fileActions) Expanded(child: _BarButton(a)),
              VerticalDivider(
                width: 9,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: brand.textMuted.withValues(alpha: 0.3),
              ),
              for (final a in videoActions) Expanded(child: _BarButton(a)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton(this.action);

  final BarAction action;

  @override
  Widget build(BuildContext context) {
    final enabled = action.onPressed != null;
    final brand = Brand.of(context);
    final color = enabled
        ? (action.color ?? brand.text)
        : brand.textMuted.withValues(alpha: 0.4);
    final badge = action.badge;
    return Tooltip(
      message: action.tooltip,
      child: InkWell(
        onTap: action.onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: enabled && badge != null,
              label: Text('${badge ?? 0}'),
              backgroundColor: color,
              textColor: brand.surface,
              child: Icon(action.icon, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              action.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
