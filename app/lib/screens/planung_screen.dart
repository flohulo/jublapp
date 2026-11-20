import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/planung_service.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Leiterplanung: kommende Gruppenstunden mit den eingetragenen Leitenden.
/// Man sieht, wo noch jemand fehlt, trägt sich ein oder aus und legt neue
/// Termine an (Plus in der Kopfzeile).
class PlanungScreen extends StatefulWidget {
  const PlanungScreen({super.key});

  @override
  State<PlanungScreen> createState() => _PlanungScreenState();
}

class _PlanungScreenState extends State<PlanungScreen> {
  List<PlanungTermin>? _termine;
  bool _failed = false;
  String? _errorCode;
  bool _busy = false;

  /// Zuletzt verwendeter Name, damit man sich mehrmals schnell eintragen kann.
  String _lastName = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _errorCode = null;
    });
    try {
      final termine = await context.read<PlanungService>().load();
      if (!mounted) return;
      setState(() => _termine = termine);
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

  Future<void> _change(Future<void> Function(PlanungService) action) async {
    if (_busy) return;
    final service = context.read<PlanungService>();
    final messenger = ScaffoldMessenger.of(context);
    final i18n = context.read<I18n>();
    setState(() => _busy = true);
    try {
      await action(service);
      await _load();
    } on UnauthorizedException {
      return;
    } catch (e) {
      final code = e is ApiException ? e.message : '';
      final key = switch (code) {
        'duplicate' => 'planung.error_duplicate',
        'full' => 'planung.error_full',
        'date_in_past' => 'planung.error_past',
        'not_found' => 'planung.error_gone',
        _ => 'planung.error_save',
      };
      messenger.showSnackBar(SnackBar(content: Text(i18n.t(key))));
      if (code == 'not_found') await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Wochentag und Datum, z. B. `Sa 05.12.2026`. Nimmt [I18n] direkt, weil
  /// es auch in Event-Handlern (ausserhalb von build) gebraucht wird.
  static String _dateLabel(I18n i18n, DateTime d) =>
      '${i18n.t('wetter.days_short_${d.weekday % 7}')} ${formatDate(d)}';

  Future<void> _eintragen(PlanungTermin t) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: _lastName, termin: t),
    );
    if (name == null || name.trim().isEmpty) return;
    _lastName = name.trim();
    await _change((s) => s.eintragen(t.id, name.trim()));
  }

  Future<bool> _confirm(String title, String text) async {
    final i18n = context.read<I18n>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(i18n.t('common.cancel')),
          ),
          TextButton(
            key: const Key('planung-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(i18n.t('common.remove')),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _austragen(PlanungTermin t, PlanungEintrag e) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.remove_person_title'),
      i18n.t('planung.remove_person_text', {
        'name': e.name,
        'termin': '${_dateLabel(i18n, t.datum)}, ${t.titel}',
      }),
    );
    if (ok) await _change((s) => s.austragen(e.id));
  }

  Future<void> _deleteTermin(PlanungTermin t) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.delete_title'),
      i18n.t('planung.delete_text', {
        'termin': '${_dateLabel(i18n, t.datum)}, ${t.titel}',
      }),
    );
    if (ok) await _change((s) => s.removeTermin(t.id));
  }

  Future<void> _addTermin() async {
    final result = await showDialog<_NeuerTermin>(
      context: context,
      builder: (_) => const _TerminDialog(),
    );
    if (result == null) return;
    await _change(
      (s) => s.addTermin(
        datum: formatDate(result.datum),
        titel: result.titel,
        benoetigt: result.benoetigt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('planung.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      action: HeaderAction(
        key: const Key('planung-add-termin'),
        icon: FontAwesomeIcons.plus,
        tooltip: context.t('planung.add_termin'),
        onPressed: _busy || _termine == null ? null : _addTermin,
      ),
      padBody: true,
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          Text(context.t('planung.load_error'), textAlign: TextAlign.center),
          if (_errorCode != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('planung.error_code', {'code': _errorCode}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('planung-retry'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: _load,
            child: Text(context.t('planung.retry')),
          ),
        ],
      );
    }
    final termine = _termine;
    if (termine == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (termine.isEmpty) {
      return Text(
        context.t('planung.empty'),
        key: const Key('planung-empty'),
        textAlign: TextAlign.center,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final t in termine) ...[
          _buildTermin(context, t),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildTermin(BuildContext context, PlanungTermin t) {
    final complete = t.fehlend == 0;
    return Container(
      key: Key('planung-termin-${t.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(
            color: complete ? AppColors.success : AppColors.error,
            width: 4,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _dateLabel(context.watch<I18n>(), t.datum),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(t.titel),
                  ],
                ),
              ),
              IconButton(
                key: Key('planung-delete-${t.id}'),
                tooltip: context.t('planung.delete_title'),
                icon: const FaIcon(FontAwesomeIcons.trashCan, size: 16),
                onPressed: _busy ? null : () => _deleteTermin(t),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            complete
                ? context.t('planung.status_complete', {
                    'count': t.leitende.length,
                  })
                : context.t('planung.status_missing', {
                    'missing': t.fehlend,
                    'needed': t.benoetigt,
                  }),
            key: Key('planung-status-${t.id}'),
            style: TextStyle(
              color: complete ? AppColors.success : AppColors.error,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final e in t.leitende)
                InputChip(
                  key: Key('planung-person-${e.id}'),
                  label: Text(e.name),
                  onDeleted: _busy ? null : () => _austragen(t, e),
                  deleteButtonTooltipMessage: context.t('common.remove'),
                ),
              ActionChip(
                key: Key('planung-eintragen-${t.id}'),
                avatar: const FaIcon(FontAwesomeIcons.userPlus, size: 14),
                label: Text(context.t('planung.sign_up')),
                onPressed: _busy ? null : () => _eintragen(t),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial, required this.termin});
  final String initial;
  final PlanungTermin termin;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _ok() {
    if (_name.text.trim().isEmpty) return;
    Navigator.pop(context, _name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('planung.sign_up_title')),
      content: TextField(
        key: const Key('planung-name'),
        controller: _name,
        autofocus: true,
        maxLength: 60,
        onSubmitted: (_) => _ok(),
        decoration: jublaInputDecoration(
          hint: context.t('planung.placeholder_name'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('common.cancel')),
        ),
        TextButton(
          key: const Key('planung-name-ok'),
          onPressed: _ok,
          child: Text(context.t('planung.sign_up')),
        ),
      ],
    );
  }
}

class _NeuerTermin {
  const _NeuerTermin(this.datum, this.titel, this.benoetigt);
  final DateTime datum;
  final String titel;
  final int benoetigt;
}

class _TerminDialog extends StatefulWidget {
  const _TerminDialog();

  @override
  State<_TerminDialog> createState() => _TerminDialogState();
}

class _TerminDialogState extends State<_TerminDialog> {
  DateTime? _datum;
  final _date = TextEditingController();
  final _titel = TextEditingController();
  final _needed = TextEditingController(text: '2');
  String? _dateError;
  String? _titelError;
  String? _neededError;

  @override
  void dispose() {
    _date.dispose();
    _titel.dispose();
    _needed.dispose();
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
    final needed = int.tryParse(_needed.text);
    setState(() {
      _dateError = _datum == null ? i18n.t('planung.error_date') : null;
      _titelError = _titel.text.trim().isEmpty
          ? i18n.t('planung.error_title')
          : null;
      _neededError = needed == null || needed < 1 || needed > 20
          ? i18n.t('planung.error_needed')
          : null;
    });
    if (_dateError != null || _titelError != null || _neededError != null) {
      return;
    }
    Navigator.pop(context, _NeuerTermin(_datum!, _titel.text.trim(), needed!));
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
            const SizedBox(height: 16),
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
            const SizedBox(height: 16),
            FormGroup(
              label: context.t('planung.label_needed'),
              child: JublaTextField(
                fieldKey: const Key('planung-termin-needed'),
                controller: _needed,
                keyboardType: TextInputType.number,
                errorText: _neededError,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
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
