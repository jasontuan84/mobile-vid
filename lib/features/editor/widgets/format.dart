import '../../../domain/project.dart';
import '../../../l10n/generated/app_localizations.dart';

/// mm:ss, or h:mm:ss past an hour.
String formatClock(int us) {
  final total = us ~/ usPerSecond;
  final h = total ~/ 3600, m = (total ~/ 60) % 60, s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// mm:ss.t, for the playhead.
String formatPrecise(int us) {
  final tenths = (us ~/ 100000) % 10;
  return '${formatClock(us)}.$tenths';
}

/// Seconds with one decimal, like "0.5s".
String formatSeconds(int us) => '${(us / usPerSecond).toStringAsFixed(1)}s';

String editedAgo(AppLocalizations l10n, DateTime when) {
  final d = DateTime.now().difference(when);
  if (d.inMinutes < 1) return l10n.editedJustNow;
  if (d.inHours < 1) return l10n.editedMinutes(d.inMinutes);
  if (d.inDays < 1) return l10n.editedHours(d.inHours);
  return l10n.editedDays(d.inDays);
}

/// File size like "86 MB".
String formatBytes(int bytes) {
  if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
  if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).round()} MB';
  return '${(bytes / 1024).round()} KB';
}
