import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/brand.dart';
import '../../data/library_client.dart';
import '../../l10n/generated/app_localizations.dart';

/// Asks for the online library's address, with a button to check it.
Future<void> editLibraryAddress(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _LibraryAddressDialog(),
);

class _LibraryAddressDialog extends StatefulWidget {
  const _LibraryAddressDialog();

  @override
  State<_LibraryAddressDialog> createState() => _LibraryAddressDialogState();
}

class _LibraryAddressDialogState extends State<_LibraryAddressDialog> {
  late final _text = TextEditingController(
    text: SettingsScope.of(context).settings.libraryUrl,
  );
  bool? _reachable;
  var _checking = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _url =>
      _text.text.trim().isEmpty ? defaultLibraryUrl : _text.text.trim();

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _reachable = null;
    });
    final client = LibraryClient(_url);
    final ok = await client.ping();
    client.close();
    if (mounted) {
      setState(() {
        _checking = false;
        _reachable = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reachable = _reachable;
    return AlertDialog(
      title: Text(l10n.libraryAddress),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'https://library.example.com',
              helperText: l10n.libraryAddressHint(defaultLibraryUrl),
              helperMaxLines: 2,
            ),
            onChanged: (_) => setState(() => _reachable = null),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton(
                onPressed: _checking ? null : _check,
                child: Text(l10n.libraryCheck),
              ),
              const SizedBox(width: 12),
              if (_checking)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (reachable != null) ...[
                Icon(
                  reachable ? Icons.check_circle : Icons.error_outline,
                  size: 18,
                  color: reachable ? Brand.teal : Brand.coral,
                ),
                const SizedBox(width: 6),
                Text(
                  reachable ? l10n.libraryReachable : l10n.libraryUnreachable,
                ),
              ],
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            SettingsScope.of(context).setLibraryUrl(_text.text);
            Navigator.pop(context);
          },
          child: Text(l10n.librarySave),
        ),
      ],
    );
  }
}
