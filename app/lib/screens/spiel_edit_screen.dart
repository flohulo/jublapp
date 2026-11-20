import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../services/api_client.dart';
import '../services/spiele_service.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Spiel anlegen ([spiel] leer) oder bearbeiten. Gespeichert wird im Google
/// Sheet; gibt `true` zurück, wenn gespeichert wurde.
class SpielEditScreen extends StatefulWidget {
  const SpielEditScreen({super.key, this.spiel, this.kategorien = const []});

  final Spiel? spiel;

  /// Bestehende Kategorien als Vorschläge.
  final List<String> kategorien;

  @override
  State<SpielEditScreen> createState() => _SpielEditScreenState();
}

class _SpielEditScreenState extends State<SpielEditScreen> {
  late final Spiel? _original = widget.spiel;
  late final _name = TextEditingController(text: _original?.name ?? '');
  late final _beschreibung = TextEditingController(
    text: _original?.beschreibung ?? '',
  );
  late final _kategorie = TextEditingController(
    text: _original?.kategorie ?? '',
  );
  late final _kinderMin = _numberController(_original?.kinderMin);
  late final _kinderMax = _numberController(_original?.kinderMax);
  late final _alterMin = _numberController(_original?.alterMin);
  late final _alterMax = _numberController(_original?.alterMax);
  late final _dauer = _numberController(_original?.dauer);
  late final _material = TextEditingController(text: _original?.material ?? '');
  late SpielOrt? _ort = _original?.ort;

  bool _saving = false;
  String? _nameError;
  String? _kinderError;
  String? _alterError;
  String? _error;

  static TextEditingController _numberController(int? value) =>
      TextEditingController(text: value?.toString() ?? '');

  @override
  void dispose() {
    for (final c in [
      _name,
      _beschreibung,
      _kategorie,
      _kinderMin,
      _kinderMax,
      _alterMin,
      _alterMax,
      _dauer,
      _material,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  static bool _ordered(int? min, int? max) =>
      min == null || max == null || min <= max;

  Future<void> _save() async {
    final i18n = context.i18n;
    final spiel = Spiel(
      id: _original?.id ?? 0,
      name: _name.text.trim(),
      beschreibung: _beschreibung.text.trim(),
      kategorie: _kategorie.text.trim(),
      ort: _ort,
      kinderMin: _int(_kinderMin),
      kinderMax: _int(_kinderMax),
      alterMin: _int(_alterMin),
      alterMax: _int(_alterMax),
      dauer: _int(_dauer),
      material: _material.text.trim(),
    );
    setState(() {
      _error = null;
      _nameError = spiel.name.isEmpty ? i18n.t('spiele.edit_error_name') : null;
      _kinderError = _ordered(spiel.kinderMin, spiel.kinderMax)
          ? null
          : i18n.t('spiele.edit_error_range');
      _alterError = _ordered(spiel.alterMin, spiel.alterMax)
          ? null
          : i18n.t('spiele.edit_error_range');
    });
    if (_nameError != null || _kinderError != null || _alterError != null) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final service = context.read<SpieleService>();
    try {
      final original = _original;
      if (original == null) {
        await service.create(spiel);
      } else {
        await service.update(original, spiel);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on UnauthorizedException {
      // Der ApiClient führt zur Anmeldung zurück.
    } catch (e) {
      if (!mounted) return;
      final code = e is ApiException ? e.message : '';
      setState(() {
        _saving = false;
        _error = i18n.t(
          code == 'conflict'
              ? 'spiele.edit_error_conflict'
              : 'spiele.edit_error_save',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return PageScaffold(
      title: context.t(_original == null ? 'spiele.add' : 'spiele.edit'),
      leadingTooltip: context.t('common.close'),
      onLeading: _saving ? null : () => Navigator.of(context).pop(false),
      action: HeaderAction(
        key: const Key('spiel-save-header'),
        icon: FontAwesomeIcons.check,
        tooltip: context.t('spiele.edit_save'),
        spinning: _saving,
        onPressed: _saving ? null : _save,
      ),
      padBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormGroup(
            label: context.t('spiele.edit_name'),
            child: TextField(
              key: const Key('spiel-name'),
              controller: _name,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: jublaInputDecoration(errorText: _nameError),
            ),
          ),
          FormGroup(
            label: context.t('spiele.kategorie'),
            child: _KategorieField(
              controller: _kategorie,
              vorschlaege: widget.kategorien,
            ),
          ),
          gap,
          FormGroup(
            label: context.t('spiele.ort'),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final o in SpielOrt.values)
                  ChoiceChip(
                    key: Key('spiel-ort-${o.name}'),
                    label: Text(context.t('spiele.ort_${o.name}')),
                    selected: _ort == o,
                    onSelected: (selected) =>
                        setState(() => _ort = selected ? o : null),
                  ),
              ],
            ),
          ),
          gap,
          _rangeRow(
            context,
            label: context.t('spiele.kinder'),
            min: _kinderMin,
            max: _kinderMax,
            keyPrefix: 'spiel-kinder',
            error: _kinderError,
          ),
          gap,
          _rangeRow(
            context,
            label: context.t('spiele.alter'),
            min: _alterMin,
            max: _alterMax,
            keyPrefix: 'spiel-alter',
            error: _alterError,
          ),
          gap,
          FormGroup(
            label: context.t('spiele.edit_dauer'),
            child: _numberField(const Key('spiel-dauer'), _dauer),
          ),
          gap,
          FormGroup(
            label: context.t('spiele.material'),
            child: TextField(
              key: const Key('spiel-material'),
              controller: _material,
              maxLength: 500,
              decoration: jublaInputDecoration(),
            ),
          ),
          FormGroup(
            label: context.t('spiele.edit_beschreibung'),
            child: TextField(
              key: const Key('spiel-beschreibung'),
              controller: _beschreibung,
              minLines: 5,
              maxLines: 12,
              maxLength: 4000,
              textCapitalization: TextCapitalization.sentences,
              decoration: jublaInputDecoration(),
            ),
          ),
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('spiel-error'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error),
            ),
            gap,
          ],
          FilledButton.icon(
            key: const Key('spiel-save'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _saving ? null : _save,
            icon: const FaIcon(FontAwesomeIcons.check, size: 14),
            label: Text(context.t('spiele.edit_save')),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('spiele.edit_hint'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _rangeRow(
    BuildContext context, {
    required String label,
    required TextEditingController min,
    required TextEditingController max,
    required String keyPrefix,
    String? error,
  }) => FormGroup(
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _numberField(
                Key('$keyPrefix-min'),
                min,
                hint: context.t('spiele.edit_von'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _numberField(
                Key('$keyPrefix-max'),
                max,
                hint: context.t('spiele.edit_bis'),
              ),
            ),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              error,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
      ],
    ),
  );

  Widget _numberField(
    Key key,
    TextEditingController controller, {
    String? hint,
  }) => TextField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ],
    decoration: jublaInputDecoration(hint: hint),
  );
}

/// Textfeld für die Kategorie mit Vorschlägen aus den bestehenden Spielen.
class _KategorieField extends StatefulWidget {
  const _KategorieField({required this.controller, required this.vorschlaege});

  final TextEditingController controller;
  final List<String> vorschlaege;

  @override
  State<_KategorieField> createState() => _KategorieFieldState();
}

class _KategorieFieldState extends State<_KategorieField> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        return widget.vorschlaege.where(
          (k) => k.toLowerCase().contains(q) && k.toLowerCase() != q,
        );
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
            key: const Key('spiel-kategorie'),
            controller: controller,
            focusNode: focusNode,
            maxLength: 50,
            decoration: jublaInputDecoration(),
            onSubmitted: (_) => onSubmitted(),
          ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200, maxWidth: 360),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onSelected(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
