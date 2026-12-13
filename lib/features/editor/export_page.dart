import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services.dart';
import '../../core/theme/brand.dart';
import '../../domain/cover.dart';
import '../../domain/presets.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../media/export_service.dart';
import 'widgets/format.dart';

enum _Stage { choose, running, done, failed }

/// Pick a resolution, render, then save or share the result.
class ExportPage extends StatefulWidget {
  const ExportPage({
    super.key,
    required this.project,
    this.coverPreview,
    this.onCoverChanged,
  });

  final Project project;

  /// The cover, small, as PNG bytes.
  final Uint8List? coverPreview;

  /// Keeps the cover's export choices in the project.
  final ValueChanged<ProjectCover>? onCoverChanged;

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  late var _project = widget.project;
  var _resolution = ExportResolution.p1080;
  var _stage = _Stage.choose;
  double _progress = 0;
  File? _output;
  bool _saved = false;

  ExportService get _exporter => ServicesScope.of(context).exporter;

  int _estimateBytes(ExportResolution r) {
    final seconds = _project.durationUs / usPerSecond;
    return ((r.videoKbps + _project.audioBitrateKbps) * 1000 / 8 * seconds)
        .round();
  }

  Future<void> _start() async {
    setState(() {
      _stage = _Stage.running;
      _progress = 0;
      _saved = false;
    });
    try {
      final file = await _exporter.export(
        _project,
        _resolution,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _output = file;
        _stage = _Stage.done;
      });
    } on ExportCancelled {
      if (mounted) setState(() => _stage = _Stage.choose);
    } on Object {
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final file = _output;
    if (file == null) return;
    try {
      if (!await Gal.hasPermission(toAlbum: true)) {
        await Gal.requestPermission(toAlbum: true);
      }
      await Gal.putVideo(file.path, album: 'MobileVID');
      if (!mounted) return;
      setState(() => _saved = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.savedToGallery)));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
    }
  }

  Future<void> _share() async {
    final file = _output;
    if (file == null) return;
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Theme(
      data: Brand.editorTheme(context),
      child: PopScope(
        canPop: _stage != _Stage.running,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.exportVideo),
            automaticallyImplyLeading: _stage != _Stage.running,
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: switch (_stage) {
                _Stage.choose => _choose(l10n),
                _Stage.running => _running(l10n),
                _Stage.done => _done(l10n),
                _Stage.failed => _failed(l10n),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _choose(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: ListView(children: _chooseItems(l10n))),
      const SizedBox(height: 12),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: _start,
        icon: const Icon(Icons.file_upload_outlined),
        label: Text(l10n.exportVideo),
      ),
    ],
  );

  void _setCover(ProjectCover cover) {
    setState(() => _project = _project.copyWith(cover: cover));
    widget.onCoverChanged?.call(cover);
  }

  Widget _coverOptions(AppLocalizations l10n) {
    final cover = _project.cover;
    if (cover == null) {
      return Text(
        l10n.coverNoneHint,
        style: TextStyle(color: Brand.of(context).textMuted),
      );
    }
    final png = widget.coverPreview;
    final ratio = _project.aspect.ratio;
    return Container(
      decoration: BoxDecoration(
        color: Brand.of(context).surfaceHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: (96 * ratio).clamp(54.0, 128.0),
              height: (96 * ratio).clamp(54.0, 128.0) / ratio,
              child: png == null
                  ? ColoredBox(color: Brand.of(context).surfaceHighest)
                  : Image.memory(png, fit: BoxFit.cover),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                SwitchListTile(
                  dense: true,
                  title: Text(l10n.coverFirstFrame),
                  subtitle: Text(l10n.coverFirstFrameHint),
                  value: cover.firstFrame,
                  onChanged: (v) => _setCover(cover.copyWith(firstFrame: v)),
                ),
                SwitchListTile(
                  dense: true,
                  title: Text(l10n.coverEmbed),
                  subtitle: Text(l10n.coverEmbedHint),
                  value: cover.embed,
                  onChanged: (v) => _setCover(cover.copyWith(embed: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _chooseItems(AppLocalizations l10n) => [
    Text(
      l10n.resolution,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Brand.coral,
      ),
    ),
    const SizedBox(height: 10),
    for (final r in ExportResolution.values)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _ResolutionTile(
          resolution: r,
          size: _project.aspect.frameSize(r.shortSide),
          estimate: l10n.estimatedSize(formatBytes(_estimateBytes(r))),
          selected: r == _resolution,
          onTap: () => setState(() => _resolution = r),
        ),
      ),
    const SizedBox(height: 8),
    Text(
      '${_project.aspect.label} · ${_project.fps} fps · '
      'AAC ${_project.audioBitrateKbps} kbps · ${formatClock(_project.durationUs)}',
      style: TextStyle(color: Brand.of(context).textMuted),
    ),
    const SizedBox(height: 24),
    Text(
      l10n.cover,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Brand.coral,
      ),
    ),
    const SizedBox(height: 10),
    _coverOptions(l10n),
  ];

  Widget _running(AppLocalizations l10n) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 160,
          height: 160,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: _progress,
                strokeWidth: 10,
                backgroundColor: Brand.of(context).surfaceHigh,
              ),
              Center(
                child: Text(
                  '${(_progress * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.exportingAt(_resolution.label),
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.exportKeepOpen,
          textAlign: TextAlign.center,
          style: TextStyle(color: Brand.of(context).textMuted),
        ),
        const SizedBox(height: 32),
        OutlinedButton(onPressed: _exporter.cancel, child: Text(l10n.cancel)),
      ],
    ),
  );

  Widget _done(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Spacer(),
      const Icon(Icons.check_circle, size: 88, color: Brand.teal),
      const SizedBox(height: 16),
      Text(
        l10n.exportDone,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
      if (_output != null)
        FutureBuilder<int>(
          future: _output!.length(),
          builder: (context, snap) => Text(
            '${_resolution.label} · ${snap.hasData ? formatBytes(snap.data!) : ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: Brand.of(context).textMuted),
          ),
        ),
      const Spacer(),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: _saved ? null : _save,
        icon: Icon(_saved ? Icons.check : Icons.download_outlined),
        label: Text(_saved ? l10n.savedToGallery : l10n.saveToGallery),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: _share,
        icon: const Icon(Icons.share_outlined),
        label: Text(l10n.share),
      ),
    ],
  );

  Widget _failed(AppLocalizations l10n) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Icon(Icons.error_outline, size: 72, color: Brand.coral),
      const SizedBox(height: 16),
      Text(
        l10n.exportFailed,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: _start, child: Text(l10n.tryAgain)),
    ],
  );
}

class _ResolutionTile extends StatelessWidget {
  const _ResolutionTile({
    required this.resolution,
    required this.size,
    required this.estimate,
    required this.selected,
    required this.onTap,
  });

  final ExportResolution resolution;
  final ({int width, int height}) size;
  final String estimate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Brand.of(context).surfaceHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Brand.coral : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? Brand.coral : Brand.of(context).textMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    resolution.label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${size.width} × ${size.height}',
                    style: TextStyle(color: Brand.of(context).textMuted),
                  ),
                ],
              ),
            ),
            Text(estimate, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ),
  );
}
