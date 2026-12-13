import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services.dart';
import '../../../core/theme/brand.dart';
import '../../../domain/project.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../media/clip_export.dart';
import '../../../media/export_service.dart';
import '../editor_controller.dart';
import 'format.dart';
import 'sheets.dart';

/// Saves the selected clip on its own: a video (or its sound), a photo or
/// a sound. Photos and videos go to the gallery; sounds, which the gallery
/// does not take, go where the user picks in the system's save dialog.
class ClipExportSheet extends StatefulWidget {
  const ClipExportSheet({super.key, required this.editor, required this.clip});

  final EditorController editor;
  final Clip clip;

  @override
  State<ClipExportSheet> createState() => _ClipExportSheetState();
}

class _ClipExportSheetState extends State<ClipExportSheet> {
  late var _kind = exportKindsOf(widget.clip).first;
  var _edits = true;

  /// Progress from 0 to 1 while exporting, else null.
  double? _progress;
  ExportService? _exporter;

  Clip get clip => widget.clip;

  @override
  void dispose() {
    // Closing the sheet stops an export still running.
    if (_progress != null) _exporter?.cancel();
    super.dispose();
  }

  /// Exports, then saves to the gallery, or a sound through the system's
  /// save dialog.
  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final exporter = _exporter = ServicesScope.of(context).exporter;
    setState(() => _progress = 0);
    final File file;
    try {
      file = await exporter.exportClip(
        widget.editor.project,
        clip,
        _kind,
        edits: _edits,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
    } on ExportCancelled {
      if (mounted) setState(() => _progress = null);
      return;
    } on Object {
      if (mounted) setState(() => _progress = null);
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
      return;
    }
    if (!mounted) return;
    setState(() => _progress = null);
    try {
      if (_kind == ClipExportKind.audio) {
        final name = file.uri.pathSegments.last;
        final mime = _audioMime(name);
        final Uri? saved;
        if (FilePicker.supportsSaveFileFromStream) {
          saved = await FilePicker.saveFileFromStream(
            fileName: name,
            mimeType: mime,
            data: file.openRead().map(Uint8List.fromList),
          );
        } else {
          saved = await FilePicker.saveFile(
            fileName: name,
            mimeType: mime,
            bytes: await file.readAsBytes(),
          );
        }
        // Null: the dialog was cancelled; the sheet stays for another try.
        if (saved == null) return;
        HapticFeedback.lightImpact();
        messenger.showSnackBar(SnackBar(content: Text(l10n.savedFile)));
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (!await Gal.hasPermission(toAlbum: true)) {
        await Gal.requestPermission(toAlbum: true);
      }
      if (_kind == ClipExportKind.image) {
        await Gal.putImage(file.path, album: 'MobileVID');
      } else {
        await Gal.putVideo(file.path, album: 'MobileVID');
      }
      HapticFeedback.lightImpact();
      messenger.showSnackBar(SnackBar(content: Text(l10n.savedToGallery)));
      if (mounted) Navigator.of(context).pop();
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
    }
  }

  /// What comes out, in a few words.
  String _what(AppLocalizations l10n) {
    final ext = exportExtension(
      clip,
      _kind,
      edits: _edits,
      sourceExtension: (clip.media ?? '').split('.').last,
    ).toUpperCase();
    if (_kind == ClipExportKind.image) {
      return _edits && clip.chromaKey != null ? l10n.exportPngTransparent : ext;
    }
    // Without edits, the whole source.
    final length = _edits
        ? clip.durationUs
        : clip.sourceDurationUs ?? clip.durationUs;
    return '$ext · ${formatClock(length)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kinds = exportKindsOf(clip);
    final busy = _progress != null;
    final audio = _kind == ClipExportKind.audio;
    return PopScope(
      canPop: !busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: l10n.exportClip, subtitle: _what(l10n)),
          if (kinds.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: SegmentedButton<ClipExportKind>(
                segments: [
                  ButtonSegment(
                    value: ClipExportKind.video,
                    icon: const Icon(Icons.movie_outlined),
                    label: Text(l10n.exportAsVideo),
                  ),
                  ButtonSegment(
                    value: ClipExportKind.audio,
                    icon: const Icon(Icons.graphic_eq),
                    label: Text(l10n.exportAsAudio),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: busy
                    ? null
                    : (s) => setState(() => _kind = s.first),
              ),
            ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text(l10n.applyEdits),
            subtitle: Text(
              _edits ? l10n.applyEditsOn : l10n.applyEditsOff,
              style: TextStyle(
                fontSize: 12,
                color: Brand.of(context).textMuted,
              ),
            ),
            value: _edits,
            onChanged: busy ? null : (v) => setState(() => _edits = v),
          ),
          if (audio)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                l10n.audioSaveHint,
                style: TextStyle(
                  fontSize: 12,
                  color: Brand.of(context).textMuted,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: busy
                ? Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: _progress! > 0 ? _progress : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: () => _exporter?.cancel(),
                        child: Text(l10n.cancel),
                      ),
                    ],
                  )
                : FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.download),
                    label: Text(l10n.save),
                  ),
          ),
        ],
      ),
    );
  }
}

/// MIME type of a sound file by its extension.
String _audioMime(String name) => switch (name.split('.').last.toLowerCase()) {
  'm4a' || 'mp4' || 'aac' => 'audio/mp4',
  'mp3' => 'audio/mpeg',
  'wav' => 'audio/wav',
  'ogg' || 'opus' => 'audio/ogg',
  'flac' => 'audio/flac',
  _ => 'audio/*',
};
