import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../i18n/i18n.dart';
import '../services/vorlage_service.dart';
import '../theme.dart';
import 'form_widgets.dart';

/// Rückfrage nach dem Scannen eines Schubladen-Codes. Gibt die Menge zurück
/// (bei [EinkaufVorlage.mengeFrei] die eingegebene, sonst die Vorgabe) oder
/// `null`, wenn abgebrochen wurde.
Future<String?> showScanDialog(
  BuildContext context,
  EinkaufVorlage vorlage, {
  bool schonOffen = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ScanDialog(vorlage: vorlage, schonOffen: schonOffen),
);

class _ScanDialog extends StatefulWidget {
  const _ScanDialog({required this.vorlage, required this.schonOffen});
  final EinkaufVorlage vorlage;
  final bool schonOffen;

  @override
  State<_ScanDialog> createState() => _ScanDialogState();
}

class _ScanDialogState extends State<_ScanDialog> {
  late final _menge = TextEditingController(text: widget.vorlage.menge);

  @override
  void dispose() {
    _menge.dispose();
    super.dispose();
  }

  void _add() => Navigator.of(
    context,
  ).pop(widget.vorlage.mengeFrei ? _menge.text.trim() : widget.vorlage.menge);

  @override
  Widget build(BuildContext context) {
    final v = widget.vorlage;
    return AlertDialog(
      key: const Key('einkauf-scan-dialog'),
      title: Text(context.t('einkauf.scan_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v.mengeFrei || v.menge.isEmpty
                  ? context.t('einkauf.scan_text', {'artikel': v.artikel})
                  : context.t('einkauf.scan_text_amount', {
                      'artikel': v.artikel,
                      'menge': v.menge,
                    }),
            ),
            if (v.mengeFrei) ...[
              const SizedBox(height: 16),
              FormGroup(
                label: context.t('einkauf.scan_amount_label'),
                child: JublaTextField(
                  fieldKey: const Key('einkauf-scan-menge'),
                  controller: _menge,
                  hint: context.t('einkauf.placeholder_amount'),
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                ),
              ),
            ],
            if (widget.schonOffen) ...[
              const SizedBox(height: 12),
              Text(
                context.t('einkauf.scan_already'),
                key: const Key('einkauf-scan-already'),
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.cancel')),
        ),
        FilledButton(
          key: const Key('einkauf-scan-add'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _add,
          child: Text(context.t('einkauf.add')),
        ),
      ],
    );
  }
}
