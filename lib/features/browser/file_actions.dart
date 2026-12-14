import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/device_storage.dart';
import '../../media/file_ops.dart';
import '../../media/media_library.dart';
import '../editor/widgets/format.dart';
import 'batch_actions.dart';

/// Copy, move and delete for the file browser: shared by the selection
/// bar and the preview dialog.
const _storage = DeviceStorage();

/// What a file action did, for the browser to list again and report.
typedef FileActionDone = ({
  BatchResult result,
  String success,

  /// The folder files went to, to offer opening it.
  String? folder,
});

/// Asks for a folder to copy or move into. Null when cancelled, or when
/// the folder has no file path, which a snack bar then says.
Future<String?> pickDestination(BuildContext context, {String? initial}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final picked = await FilePicker.pickDirectory(initialDirectory: initial);
  if (picked == null) return null;
  final dest = folderPathOf(picked, await _storage.storageRoot());
  if (dest == null) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.browserUnreadable)));
  }
  return dest;
}

/// Picks a folder, then copies or moves [files] into it, never over a
/// file there. A move copies first and then deletes the originals all at
/// once, as Android lets the app delete other apps' files only after the
/// system asks. Null when no folder was picked.
Future<FileActionDone?> copyOrMoveFiles(
  BuildContext context,
  List<MediaEntry> files, {
  required bool move,
  String? initialFolder,
}) async {
  final l10n = AppLocalizations.of(context);
  final dest = await pickDestination(context, initial: initialFolder);
  if (dest == null || !context.mounted) return null;
  final dir = Directory(dest);
  final copied = <MediaEntry>[];
  final batch = await runBatch<MediaEntry>(
    context,
    title: move ? l10n.movingFiles : l10n.copyingFiles,
    items: files,
    nameOf: (e) => e.name,
    task: (e) async {
      if (move && _sameFolder(e.path, dest)) return;
      final out = await copyOrMoveInto(e.path, dir, move: false);
      await _storage.scanFile(out);
      copied.add(e);
    },
    reasonOf: (e) => fileErrorReason(l10n, e),
  );
  var result = batch;
  if (move && copied.isNotEmpty) {
    await _delete(copied.map((e) => e.path).toList());
    final kept = copied.where((e) => File(e.path).existsSync()).toList();
    result = BatchResult(
      done: batch.done - kept.length,
      errors: [
        ...batch.errors,
        for (final e in kept) (name: e.name, reason: l10n.moveKeptOriginal),
      ],
      stopped: batch.stopped,
    );
  }
  return (
    result: result,
    success: move
        ? l10n.movedFiles(result.done)
        : l10n.copiedFiles(result.done),
    folder: dest,
  );
}

/// Deletes [files] for good after asking: the app's own dialog with their
/// size, or from Android 11 the system's, as asking twice is noise. Null
/// when the person said no.
Future<FileActionDone?> deleteFilesForGood(
  BuildContext context,
  List<MediaEntry> files,
) async {
  final l10n = AppLocalizations.of(context);
  final systemAsks = await _storage.systemConfirmsDelete();
  if (!systemAsks) {
    if (!context.mounted) return null;
    final size = files.fold<int>(0, (sum, e) => sum + e.size);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Brand.of(context).surface,
        icon: const Icon(Icons.delete_forever_outlined, color: Brand.coral),
        title: Text(l10n.deleteFilesTitle(files.length, formatBytes(size))),
        content: Text(l10n.deleteFilesBody),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Brand.coral,
              foregroundColor: Brand.onCoral,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteForever),
          ),
        ],
      ),
    );
    if (ok != true) return null;
  }
  await _delete(files.map((e) => e.path).toList());
  final kept = files.where((e) => File(e.path).existsSync()).toList();
  // Nothing gone after the system dialog: it was turned down.
  if (systemAsks && kept.length == files.length) return null;
  final done = files.length - kept.length;
  return (
    result: BatchResult(
      done: done,
      errors: [for (final e in kept) (name: e.name, reason: l10n.fileOpFailed)],
      stopped: false,
    ),
    success: l10n.deletedFiles(done),
    folder: null,
  );
}

/// Why a file action failed, in words for the summary.
String fileErrorReason(AppLocalizations l10n, Object e) =>
    e is FileSystemException
    ? (e.osError?.message ?? e.message)
    : l10n.fileOpFailed;

Future<void> _delete(List<String> paths) async {
  try {
    await _storage.deleteFiles(paths);
  } on PlatformException {
    // The caller reports what is left.
  }
}

bool _sameFolder(String file, String folder) {
  final f = folder.endsWith('/')
      ? folder.substring(0, folder.length - 1)
      : folder;
  return file.substring(0, file.lastIndexOf('/')) == f;
}
