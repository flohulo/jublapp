import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/lager_service.dart';
import '../services/planung_service.dart';
import '../theme.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';
import 'planung_screen.dart';

/// Leiterplanung verwalten (nur mit Admin-Anmeldung): Gruppenstunden anlegen
/// und löschen, einzelne Eintragungen entfernen.
class PlanungAdminScreen extends StatefulWidget {
  const PlanungAdminScreen({super.key});

  @override
  State<PlanungAdminScreen> createState() => _PlanungAdminScreenState();
}

class _PlanungAdminScreenState extends State<PlanungAdminScreen> {
  List<PlanungTermin>? _termine;
  bool _failed = false;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    if (context.read<LagerService>().isAdmin) {
      _load();
    } else {
      // Direktaufruf ohne Admin-Anmeldung: zurück zur Leiterplanung.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.planung);
    }
  }

  void _toast(String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.i18n.t(key))));
  }

  /// Führt eine Admin-Aktion aus; bei abgelaufener Anmeldung erscheint die
  /// Anmeldung erneut und die Aktion läuft danach noch einmal.
  Future<bool> _run(Future<void> Function() action) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await action();
        return true;
      } on AdminExpiredException {
        if (!mounted) return false;
        _toast('lager.admin_session_expired');
        final ok = await showAdminLoginDialog(context);
        if (ok != true || !mounted) {
          if (mounted) _close();
          return false;
        }
      } on ApiException catch (e) {
        if (!mounted) return false;
        _errorCode = e.detail;
        _toast(switch (e.message) {
          'date_in_past' => 'planung.error_past',
          'not_found' => 'planung.error_gone',
          _ => 'planung.error_save',
        });
        return false;
      } catch (_) {
        if (mounted) _toast('planung.error_save');
        return false;
      }
    }
    return false;
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _errorCode = null;
    });
    final service = context.read<PlanungService>();
    List<PlanungTermin>? result;
    final ok = await _run(() async => result = await service.load());
    if (!mounted) return;
    setState(() {
      if (ok) {
        _termine = result;
      } else {
        _failed = true;
      }
    });
  }

  Future<bool> _confirm(String title, String text, Key confirmKey) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t('common.cancel')),
          ),
          FilledButton(
            key: confirmKey,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('common.remove')),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _add() async {
    final result = await showDialog<_NeuerTermin>(
      context: context,
      builder: (_) => const _TerminDialog(),
    );
    if (result == null || !mounted) return;
    final service = context.read<PlanungService>();
    final ok = await _run(
      () => service.addTermin(
        datum: formatDate(result.datum),
        titel: result.titel,
        benoetigt: result.benoetigt,
      ),
    );
    if (ok) await _load();
  }

  Future<void> _delete(PlanungTermin t) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.delete_title'),
      i18n.t('planung.delete_text', {
        'termin': '${planungDateLabel(i18n, t.datum)}, ${t.titel}',
      }),
      const Key('planung-admin-confirm'),
    );
    if (!ok || !mounted) return;
    final service = context.read<PlanungService>();
    if (await _run(() => service.removeTermin(t.id))) await _load();
  }

  Future<void> _removePerson(PlanungTermin t, PlanungEintrag e) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.remove_person_title'),
      i18n.t('planung.remove_person_text', {
        'name': e.name,
        'termin': '${planungDateLabel(i18n, t.datum)}, ${t.titel}',
      }),
      const Key('planung-admin-confirm'),
    );
    if (!ok || !mounted) return;
    final service = context.read<PlanungService>();
    if (await _run(() => service.austragen(e.id))) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final termine = _termine;
    final isAdmin = context.read<LagerService>().isAdmin;
    return PageScaffold(
      title: context.t('planung.admin_title'),
      leadingTooltip: context.t('common.close'),
      onLeading: _close,
      padBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('planung.admin_intro'),
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('planung-add-termin'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: isAdmin ? _add : null,
            icon: const FaIcon(FontAwesomeIcons.plus, size: 16),
            label: Text(context.t('planung.add_termin')),
          ),
          const SizedBox(height: 12),
          if (!isAdmin)
            const SizedBox.shrink()
          else if (_failed) ...[
            Text(context.t('planung.load_error'), textAlign: TextAlign.center),
            if (_errorCode != null)
              SelectableText(
                context.t('planung.error_code', {'code': _errorCode}),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ] else if (termine == null)
            const Center(child: CircularProgressIndicator())
          else if (termine.isEmpty)
            Text(
              context.t('planung.admin_empty'),
              key: const Key('planung-admin-empty'),
              textAlign: TextAlign.center,
            )
          else
            for (final t in termine)
              Card(
                key: Key('planung-admin-row-${t.id}'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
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
                                  planungDateLabel(
                                    context.watch<I18n>(),
                                    t.datum,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${t.titel} · ${t.leitende.length}/${t.benoetigt}',
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('planung-delete-${t.id}'),
                            tooltip: context.t('planung.delete_title'),
                            onPressed: () => _delete(t),
                            icon: const FaIcon(
                              FontAwesomeIcons.trash,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                      if (t.leitende.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in t.leitende)
                              InputChip(
                                key: Key('planung-admin-person-${e.id}'),
                                label: Text(e.name),
                                onDeleted: () => _removePerson(t, e),
                                deleteButtonTooltipMessage: context.t(
                                  'common.remove',
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 20),
          TextButton(
            key: const Key('planung-admin-logout'),
            onPressed: () {
              context.read<LagerService>().adminLogout();
              _close();
            },
            child: Text(context.t('lager.admin_logout')),
          ),
        ],
      ),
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
