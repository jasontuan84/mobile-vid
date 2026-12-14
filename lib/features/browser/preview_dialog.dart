import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_info.dart';
import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/device_storage.dart';
import '../../media/media_library.dart';
import '../../media/media_service.dart';
import '../editor/frame_picker_page.dart';
import '../editor/widgets/format.dart';
import 'file_actions.dart';
import 'media_preview.dart';
import 'thumbnail_loader.dart' show cacheKey;

/// Opens [entry] in a dialog: the file on top, playing only when tapped,
/// then copy, move and delete, then what can be made from it. Sounds
/// split into vocal and music; videos give their sound or stills of their
/// frames. A copy, move or delete closes the dialog and returns what it
/// did, for the browser to report.
Future<FileActionDone?> showPreviewDialog(
  BuildContext context,
  MediaEntry entry,
) => showDialog<FileActionDone>(
  context: context,
  barrierColor: Colors.black87,
  builder: (_) => PreviewDialog(entry: entry),
);

class PreviewDialog extends StatefulWidget {
  const PreviewDialog({super.key, required this.entry});

  final MediaEntry entry;

  @override
  State<PreviewDialog> createState() => _PreviewDialogState();
}

/// What the dialog is doing, shown in place of its actions.
class _Work {
  _Work(this.label, {this.progress});

  final String label;

  /// 0–1, or null when unknown.
  final double? progress;
}

class _PreviewDialogState extends State<PreviewDialog> {
  MediaEntry get entry => widget.entry;

  VideoPlayerController? _video;
  AudioPlayer? _audio;
  Float32List? _peaks;
  MediaInfo? _info;

  _Work? _work;

  /// The last result: a message, and whether it went well.
  ({String text, bool ok})? _result;

  MediaService get _media => ServicesScope.of(context).media;

  @override
  void initState() {
    super.initState();
    switch (entry.type) {
      case MediaType.video:
        _video = VideoPlayerController.file(File(entry.path));
      case MediaType.audio:
        _audio = AudioPlayer();
      case MediaType.image:
        break;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _readInfo());
  }

  Future<void> _readInfo() async {
    try {
      final info = await _media.probe(entry.path);
      if (mounted) setState(() => _info = info);
    } on Object {
      // The line under the name stays short.
    }
    if (entry.type == MediaType.audio) {
      try {
        final cache = Directory(
          '${(await getTemporaryDirectory()).path}/browser_waves',
        );
        final peaks = await _media.waveformOf(
          entry.path,
          cacheDir: cache,
          key: cacheKey(entry),
        );
        if (mounted) setState(() => _peaks = peaks);
      } on Object {
        // The placeholder wave stays.
      }
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    _audio?.dispose();
    super.dispose();
  }

  void _pause() {
    _video?.pause();
    _audio?.pause();
  }

  /// Runs [task] with its progress in place of the actions.
  Future<void> _run(
    String label,
    Future<String> Function(void Function(double) progress) task, {
    required String Function(Object error) failure,
  }) async {
    _pause();
    setState(() {
      _work = _Work(label, progress: 0);
      _result = null;
    });
    try {
      final message = await task((p) {
        if (mounted) setState(() => _work = _Work(label, progress: p));
      });
      HapticFeedback.lightImpact();
      if (mounted) setState(() => _result = (text: message, ok: true));
    } on Object catch (e) {
      if (mounted) setState(() => _result = (text: failure(e), ok: false));
    } finally {
      if (mounted) setState(() => _work = null);
    }
  }

  /// Lists a new sound in music apps.
  Future<void> _saveAudio(String path) => const DeviceStorage().scanFile(path);

  Future<void> _split() {
    final l10n = AppLocalizations.of(context);
    return _run(
      l10n.separating,
      (progress) async {
        final out = await const DeviceStorage().audioOutput();
        final tmp = await getTemporaryDirectory();
        final vocals = freeFileName(out, '${entry.stem}_vocals', 'm4a');
        final music = freeFileName(out, '${entry.stem}_music', 'm4a');
        await _media.separateFile(
          entry.path,
          workDir: Directory('${tmp.path}/browser_stems'),
          vocalsOut: vocals,
          musicOut: music,
          onProgress: progress,
        );
        await _saveAudio(vocals);
        await _saveAudio(music);
        return l10n.savedStemsToMusic;
      },
      failure: (e) =>
          e is NotStereoException ? l10n.notStereo : l10n.separateFailed,
    );
  }

  Future<void> _extractAudio() {
    final l10n = AppLocalizations.of(context);
    if (_info != null && !_info!.hasAudio) {
      setState(() => _result = (text: l10n.noSoundInVideo, ok: false));
      return Future.value();
    }
    return _run(l10n.extracting, (_) async {
      final out = await const DeviceStorage().audioOutput();
      final path = freeFileName(out, entry.stem, 'm4a');
      await _media.extractAudioTo(entry.path, path);
      await _saveAudio(path);
      return l10n.savedToMusic;
    }, failure: (_) => l10n.extractFailed);
  }

  /// Picks frames in the same picker as adding frames to a project, then
  /// saves them full size to the MobileVID album.
  Future<void> _extractFrames() async {
    final l10n = AppLocalizations.of(context);
    _pause();
    final work = Directory(
      '${(await getTemporaryDirectory()).path}/browser_frames',
    );
    if (!mounted) return;
    try {
      final times = await Navigator.of(context).push<List<int>>(
        MaterialPageRoute(
          builder: (_) => FramePickerPage(
            videoPath: entry.path,
            workDir: work,
            actionLabel: (l10n, n) => l10n.saveFrames(n),
          ),
        ),
      );
      if (times == null || times.isEmpty || !mounted) return;
      await _run(l10n.savingFrames, (progress) async {
        if (!await Gal.hasPermission(toAlbum: true)) {
          await Gal.requestPermission(toAlbum: true);
        }
        for (final (i, t) in times.indexed) {
          final out = '${work.path}/${entry.stem}_${formatFileTime(t)}.jpg';
          await _media.grabFrame(entry.path, t, out);
          await Gal.putImage(out, album: AppInfo.appName);
          progress((i + 1) / times.length);
        }
        return l10n.savedPhotosToGallery(times.length);
      }, failure: (_) => l10n.exportFailed);
    } finally {
      if (await work.exists()) await work.delete(recursive: true);
    }
  }

  Future<void> _copyOrMove({required bool move}) async {
    _pause();
    final folder = entry.path.substring(0, entry.path.lastIndexOf('/'));
    final done = await copyOrMoveFiles(
      context,
      [entry],
      move: move,
      initialFolder: folder,
    );
    if (done != null && mounted) Navigator.pop(context, done);
  }

  Future<void> _delete() async {
    _pause();
    final done = await deleteFilesForGood(context, [entry]);
    if (done != null && mounted) Navigator.pop(context, done);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final busy = _work != null;
    return PopScope(
      canPop: !busy,
      child: Dialog(
        backgroundColor: Brand.of(context).surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: switch (entry.type) {
                  MediaType.audio => 220.0,
                  _ => size.height * 0.42,
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _preview(),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filled(
                        tooltip: l10n.close,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: busy ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      left: 12,
                      child: MediaTypeChip(type: entry.type, large: true),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _details(),
                        style: TextStyle(
                          fontSize: 13,
                          color: Brand.of(context).textMuted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _FileActions(
                        enabled: !busy,
                        onCopy: () => _copyOrMove(move: false),
                        onMove: () => _copyOrMove(move: true),
                        onDelete: _delete,
                      ),
                      // Actions, progress and results swap in place without
                      // the dialog jumping.
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _actions(l10n),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() => switch (entry.type) {
    MediaType.image => ImagePreview(path: entry.path),
    MediaType.video => VideoPreview(controller: _video!),
    MediaType.audio => AudioPreview(
      player: _audio!,
      path: entry.path,
      peaks: _peaks,
    ),
  };

  /// Size, picture size and length.
  String _details() {
    final info = _info;
    return [
      formatBytes(entry.size),
      if (info?.width != null &&
          info?.height != null &&
          entry.type != MediaType.audio)
        '${info!.width}×${info.height}',
      if (entry.type != MediaType.image && (info?.durationUs ?? 0) > 0)
        formatClock(info!.durationUs!),
    ].join('  ·  ');
  }

  List<Widget> _actions(AppLocalizations l10n) {
    final work = _work;
    final result = _result;
    final actions = switch (entry.type) {
      MediaType.audio => [
        _ActionTile(
          icon: Icons.call_split,
          color: Brand.teal,
          title: l10n.splitVocalMusic,
          hint: l10n.splitVocalMusicHint,
          onTap: _split,
        ),
      ],
      MediaType.video => [
        _ActionTile(
          icon: Icons.graphic_eq,
          color: Brand.teal,
          title: l10n.extractAudio,
          hint: l10n.extractAudioHint,
          onTap: _extractAudio,
        ),
        _ActionTile(
          icon: Icons.photo_library_outlined,
          color: Brand.yellow,
          title: l10n.extractKeyframes,
          hint: l10n.extractKeyframesHint,
          onTap: _extractFrames,
        ),
      ],
      MediaType.image => const <Widget>[],
    };
    return [
      if (actions.isNotEmpty) const SizedBox(height: 16),
      if (work != null)
        _Progress(work: work)
      else
        for (final a in actions) ...[a, const SizedBox(height: 8)],
      if (result != null && work == null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Icon(
                result.ok ? Icons.check_circle : Icons.error_outline,
                size: 18,
                color: result.ok ? Brand.teal : Brand.coral,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.text,
                  style: TextStyle(
                    fontSize: 13,
                    color: result.ok ? Brand.teal : Brand.coral,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }
}

/// A time as it can go in a file name: 01m02s345.
String formatFileTime(int us) {
  final ms = us ~/ 1000;
  final m = ms ~/ 60000, s = ms ~/ 1000 % 60, rest = ms % 1000;
  return '${m.toString().padLeft(2, '0')}m${s.toString().padLeft(2, '0')}s'
      '${rest.toString().padLeft(3, '0')}';
}

/// Copy, move and delete, in a row under the file's name.
class _FileActions extends StatelessWidget {
  const _FileActions({
    required this.enabled,
    required this.onCopy,
    required this.onMove,
    required this.onDelete,
  });

  final bool enabled;
  final VoidCallback onCopy;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget button(
      IconData icon,
      String label,
      String tooltip,
      VoidCallback onTap, {
      Color? color,
    }) => Expanded(
      child: Tooltip(
        message: tooltip,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: color ?? Brand.of(context).text,
            backgroundColor: Brand.of(context).surfaceHigh,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: enabled ? onTap : null,
          icon: Icon(icon, size: 18),
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
    return Row(
      children: [
        button(Icons.copy_outlined, l10n.copyTo, l10n.copyToHint, onCopy),
        const SizedBox(width: 8),
        button(
          Icons.drive_file_move_outlined,
          l10n.moveTo,
          l10n.moveToHint,
          onMove,
        ),
        const SizedBox(width: 8),
        button(
          Icons.delete_forever_outlined,
          l10n.deleteShort,
          l10n.deleteForeverHint,
          onDelete,
          color: Brand.coral,
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Brand.of(context).surfaceHigh,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 12,
                      color: Brand.of(context).textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Brand.of(context).textMuted),
          ],
        ),
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.work});

  final _Work work;

  @override
  Widget build(BuildContext context) {
    final p = work.progress;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.of(context).surfaceHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(work.label)),
              if (p != null && p > 0)
                Text(
                  '${(p * 100).round()}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: p != null && p > 0 ? p : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Colour of each media type, matching the editor's channels.
Color mediaTypeColor(MediaType t) => switch (t) {
  MediaType.image => Brand.yellow,
  MediaType.video => Brand.coral,
  MediaType.audio => Brand.teal,
};

IconData mediaTypeIcon(MediaType t) => switch (t) {
  MediaType.image => Icons.image_outlined,
  MediaType.video => Icons.videocam_outlined,
  MediaType.audio => Icons.music_note_outlined,
};

/// The small badge in a tile's top-left corner telling what the file is.
class MediaTypeChip extends StatelessWidget {
  const MediaTypeChip({super.key, required this.type, this.large = false});

  final MediaType type;
  final bool large;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(large ? 6 : 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(large ? 10 : 7),
    ),
    child: Icon(
      mediaTypeIcon(type),
      size: large ? 18 : 14,
      color: mediaTypeColor(type),
    ),
  );
}
