import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/barkasse_service.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Kassenbuch der Barkasse: Saldo, neue Einnahme oder Ausgabe buchen und
/// die letzten Buchungen ansehen oder (bei Fehlern) löschen.
class BarkasseScreen extends StatefulWidget {
  const BarkasseScreen({super.key});

  @override
  State<BarkasseScreen> createState() => _BarkasseScreenState();
}

class _BarkasseScreenState extends State<BarkasseScreen> {
  final _date = TextEditingController(text: formatDate(DateTime.now()));
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _name = TextEditingController();

  bool _einnahme = false;
  Kassenbuch? _buch;
  bool _failed = false;
  String? _errorCode;
  bool _busy = false;
  final Map<String, String?> _errors = {};

  static final _amountPattern = RegExp(r'^\d{1,5}([.,]\d{1,2})?$');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_date, _amount, _description, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _errorCode = null;
    });
    try {
      final buch = await context.read<BarkasseService>().load();
      if (!mounted) return;
      setState(() => _buch = buch);
    } on UnauthorizedException {
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _errorCode = e is ApiException ? e.detail : null;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) _date.text = formatDate(picked);
  }

  bool _validate(I18n i18n) {
    final amount = _amount.text.trim();
    final parsed = double.tryParse(amount.replaceAll(',', '.'));
    final amountOk =
        _amountPattern.hasMatch(amount) &&
        parsed != null &&
        parsed > 0 &&
        parsed <= 10000;
    final errors = <String, String?>{
      'amount': amountOk ? null : i18n.t('barkasse.error_amount'),
      'description': _description.text.trim().isEmpty
          ? i18n.t('barkasse.error_description')
          : null,
      'name': _name.text.trim().isEmpty ? i18n.t('barkasse.error_name') : null,
    };
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    return errors.values.every((e) => e == null);
  }

  Future<void> _book() async {
    if (_busy) return;
    final i18n = context.read<I18n>();
    final service = context.read<BarkasseService>();
    final messenger = ScaffoldMessenger.of(context);
    if (!_validate(i18n)) return;
    setState(() => _busy = true);
    try {
      await service.add(
        datum: _date.text.trim(),
        einnahme: _einnahme,
        betrag: _amount.text.trim(),
        beschreibung: _description.text.trim(),
        erfasstVon: _name.text.trim(),
      );
      _amount.clear();
      _description.clear();
      messenger.showSnackBar(
        SnackBar(content: Text(i18n.t('barkasse.booked'))),
      );
      await _load();
    } on UnauthorizedException {
      return;
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(i18n.t('barkasse.error_save'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Buchung b) async {
    final i18n = context.read<I18n>();
    final service = context.read<BarkasseService>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(i18n.t('barkasse.delete_title')),
        content: Text(
          i18n.t('barkasse.delete_text', {
            'text': b.beschreibung,
            'amount': formatChf(b.betragRappen),
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(i18n.t('common.cancel')),
          ),
          TextButton(
            key: const Key('barkasse-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(i18n.t('common.remove')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await service.remove(b.id);
      await _load();
    } on UnauthorizedException {
      return;
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(i18n.t('barkasse.error_save'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('barkasse.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.overview),
      body: FormColumn(
        children: [
          _buildSaldo(context),
          _buildForm(context),
          _buildList(context),
        ],
      ),
    );
  }

  Widget _buildSaldo(BuildContext context) {
    final saldo = _buch?.saldoRappen;
    return Container(
      padding: const EdgeInsets.all(16),
      color: AppColors.primary,
      child: Column(
        children: [
          Text(
            context.t('barkasse.saldo'),
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            saldo == null ? '–' : 'CHF ${formatChf(saldo)}',
            key: const Key('barkasse-saldo'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t('barkasse.new_entry'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          key: const Key('barkasse-type'),
          segments: [
            ButtonSegment(
              value: false,
              label: Text(context.t('barkasse.ausgabe')),
              icon: const FaIcon(FontAwesomeIcons.minus, size: 14),
            ),
            ButtonSegment(
              value: true,
              label: Text(context.t('barkasse.einnahme')),
              icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
            ),
          ],
          selected: {_einnahme},
          onSelectionChanged: (s) => setState(() => _einnahme = s.first),
        ),
        const SizedBox(height: 16),
        FormGroup(
          label: context.t('barkasse.label_date'),
          child: JublaTextField(
            fieldKey: const Key('barkasse-date'),
            controller: _date,
            readOnly: true,
            onTap: _pickDate,
            suffixIcon: IconButton(
              icon: const FaIcon(FontAwesomeIcons.calendarDays, size: 18),
              onPressed: _pickDate,
            ),
          ),
        ),
        const SizedBox(height: 16),
        FormGroup(
          label: context.t('barkasse.label_amount'),
          child: JublaTextField(
            fieldKey: const Key('barkasse-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            hint: '0.00',
            errorText: _errors['amount'],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              LengthLimitingTextInputFormatter(8),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FormGroup(
          label: context.t('barkasse.label_description'),
          child: JublaTextField(
            fieldKey: const Key('barkasse-description'),
            controller: _description,
            hint: context.t('barkasse.placeholder_description'),
            errorText: _errors['description'],
            inputFormatters: [LengthLimitingTextInputFormatter(200)],
          ),
        ),
        const SizedBox(height: 16),
        FormGroup(
          label: context.t('barkasse.label_name'),
          child: JublaTextField(
            fieldKey: const Key('barkasse-name'),
            controller: _name,
            errorText: _errors['name'],
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('barkasse-book'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _busy ? null : _book,
          icon: const FaIcon(FontAwesomeIcons.check, size: 16),
          label: Text(context.t('barkasse.book')),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          Text(context.t('barkasse.load_error'), textAlign: TextAlign.center),
          if (_errorCode != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('barkasse.error_code', {'code': _errorCode}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('barkasse-retry'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: _load,
            child: Text(context.t('barkasse.retry')),
          ),
        ],
      );
    }
    final buch = _buch;
    if (buch == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t('barkasse.history'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (buch.buchungen.isEmpty)
          Text(context.t('barkasse.empty'), key: const Key('barkasse-empty')),
        for (final b in buch.buchungen)
          Material(
            color: Colors.white,
            child: ListTile(
              key: Key('barkasse-entry-${b.id}'),
              title: Text(b.beschreibung),
              subtitle: Text('${formatDate(b.datum)} · ${b.erfasstVon}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${b.betragRappen > 0 ? '+' : ''}${formatChf(b.betragRappen)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: b.betragRappen < 0
                          ? AppColors.error
                          : AppColors.success,
                    ),
                  ),
                  IconButton(
                    key: Key('barkasse-delete-${b.id}'),
                    tooltip: context.t('common.remove'),
                    icon: const FaIcon(FontAwesomeIcons.trashCan, size: 16),
                    onPressed: _busy ? null : () => _delete(b),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
