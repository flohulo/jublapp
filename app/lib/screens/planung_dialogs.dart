import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../widgets/form_widgets.dart';

/// Ein Textfeld eines Formulars der Leiterplanung.
class PlanungFeld {
  const PlanungFeld({
    required this.id,
    required this.label,
    this.hint,
    this.initial = '',
    this.errorKey,
    this.maxLength = 200,
  });

  /// Schlüssel im Ergebnis und im Widget-Key (`planung-field-<id>`).
  final String id;
  final String label;
  final String? hint;
  final String initial;

  /// Übersetzungsschlüssel der Fehlermeldung; ohne Angabe ist das Feld optional.
  final String? errorKey;
  final int maxLength;
}

/// Formular mit Textfeldern: gibt die getrimmten Werte nach [PlanungFeld.id]
/// zurück oder `null` bei Abbruch. Pflichtfelder (mit [PlanungFeld.errorKey])
/// dürfen nicht leer sein.
Future<Map<String, String>?> showPlanungFormDialog(
  BuildContext context, {
  required String title,
  String? intro,
  required String okLabel,
  required List<PlanungFeld> felder,
}) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) =>
      _FormDialog(title: title, intro: intro, okLabel: okLabel, felder: felder),
);

class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.intro,
    required this.okLabel,
    required this.felder,
  });

  final String title;
  final String? intro;
  final String okLabel;
  final List<PlanungFeld> felder;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  late final Map<String, TextEditingController> _ctrl = {
    for (final f in widget.felder) f.id: TextEditingController(text: f.initial),
  };
  final Map<String, String?> _errors = {};

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _ok() {
    final i18n = context.read<I18n>();
    var valid = true;
    setState(() {
      for (final f in widget.felder) {
        final empty = _ctrl[f.id]!.text.trim().isEmpty;
        final missing = empty && f.errorKey != null;
        _errors[f.id] = missing ? i18n.t(f.errorKey!) : null;
        if (missing) valid = false;
      }
    });
    if (!valid) return;
    Navigator.pop(context, {
      for (final f in widget.felder) f.id: _ctrl[f.id]!.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.intro != null) ...[
              Text(widget.intro!),
              const SizedBox(height: 16),
            ],
            for (final f in widget.felder) ...[
              FormGroup(
                label: f.label,
                child: JublaTextField(
                  fieldKey: Key('planung-field-${f.id}'),
                  controller: _ctrl[f.id]!,
                  hint: f.hint,
                  errorText: _errors[f.id],
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(f.maxLength),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('common.cancel')),
        ),
        TextButton(
          key: const Key('planung-form-ok'),
          onPressed: _ok,
          child: Text(widget.okLabel),
        ),
      ],
    );
  }
}

/// Eingaben für einen neuen Termin.
class PlanungNeuerTermin {
  const PlanungNeuerTermin({
    required this.datum,
    required this.hinweis,
    required this.titel,
    required this.bemerkung,
    required this.von,
  });

  final DateTime datum;

  /// `true` für einen Hinweis ohne Gruppenstunde (z. B. Ferien).
  final bool hinweis;
  final String titel;
  final String bemerkung;
  final String von;
}

Future<PlanungNeuerTermin?> showPlanungTerminDialog(
  BuildContext context, {
  required String initialName,
}) => showDialog<PlanungNeuerTermin>(
  context: context,
  builder: (_) => _TerminDialog(initialName: initialName),
);

class _TerminDialog extends StatefulWidget {
  const _TerminDialog({required this.initialName});
  final String initialName;

  @override
  State<_TerminDialog> createState() => _TerminDialogState();
}

class _TerminDialogState extends State<_TerminDialog> {
  DateTime? _datum;
  bool _hinweis = false;
  final _date = TextEditingController();
  final _titel = TextEditingController();
  final _note = TextEditingController();
  late final _name = TextEditingController(text: widget.initialName);
  String? _dateError;
  String? _titelError;
  String? _nameError;

  @override
  void dispose() {
    _date.dispose();
    _titel.dispose();
    _note.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _datum ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      _datum = picked;
      _date.text = formatDate(picked);
      _dateError = null;
    });
  }

  void _ok() {
    final i18n = context.read<I18n>();
    setState(() {
      _dateError = _datum == null ? i18n.t('planung.error_date') : null;
      _titelError = _hinweis && _titel.text.trim().isEmpty
          ? i18n.t('planung.error_title')
          : null;
      _nameError = _name.text.trim().isEmpty
          ? i18n.t('planung.error_name')
          : null;
    });
    if (_dateError != null || _titelError != null || _nameError != null) {
      return;
    }
    Navigator.pop(
      context,
      PlanungNeuerTermin(
        datum: _datum!,
        hinweis: _hinweis,
        titel: _titel.text.trim(),
        bemerkung: _note.text.trim(),
        von: _name.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('planung.add_termin')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FormGroup(
              label: context.t('planung.label_date'),
              child: JublaTextField(
                fieldKey: const Key('planung-termin-date'),
                controller: _date,
                readOnly: true,
                onTap: _pickDate,
                errorText: _dateError,
                suffixIcon: IconButton(
                  icon: const FaIcon(FontAwesomeIcons.calendarDays, size: 18),
                  onPressed: _pickDate,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FormGroup(
              label: context.t('planung.label_kind'),
              child: Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('planung-kind-group'),
                    label: Text(context.t('planung.kind_group')),
                    selected: !_hinweis,
                    onSelected: (_) => setState(() => _hinweis = false),
                  ),
                  ChoiceChip(
                    key: const Key('planung-kind-note'),
                    label: Text(context.t('planung.kind_note')),
                    selected: _hinweis,
                    onSelected: (_) => setState(() => _hinweis = true),
                  ),
                ],
              ),
            ),
            if (_hinweis) ...[
              const SizedBox(height: 12),
              FormGroup(
                label: context.t('planung.label_title'),
                child: JublaTextField(
                  fieldKey: const Key('planung-termin-title'),
                  controller: _titel,
                  hint: context.t('planung.placeholder_title'),
                  errorText: _titelError,
                  inputFormatters: [LengthLimitingTextInputFormatter(100)],
                ),
              ),
            ],
            const SizedBox(height: 12),
            FormGroup(
              label: context.t('planung.label_note'),
              child: JublaTextField(
                fieldKey: const Key('planung-termin-note'),
                controller: _note,
                inputFormatters: [LengthLimitingTextInputFormatter(200)],
              ),
            ),
            const SizedBox(height: 12),
            FormGroup(
              label: context.t('planung.label_your_name'),
              child: JublaTextField(
                fieldKey: const Key('planung-termin-name'),
                controller: _name,
                errorText: _nameError,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('common.cancel')),
        ),
        TextButton(
          key: const Key('planung-termin-ok'),
          onPressed: _ok,
          child: Text(context.t('common.save')),
        ),
      ],
    );
  }
}
