import 'package:flutter/material.dart';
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

/// Wochentag und Datum, z. B. `Sa 05.12.2026`. Nimmt [I18n] direkt, weil es
/// auch in Event-Handlern (ausserhalb von build) gebraucht wird.
String planungDateLabel(I18n i18n, DateTime d) =>
    '${i18n.t('wetter.days_short_${d.weekday % 7}')} ${formatDate(d)}';

/// Leiterplanung: kommende Gruppenstunden aus dem Google Sheet des Semesters
/// mit den eingetragenen Leitenden. Man sieht, wo noch jemand fehlt und trägt
/// sich ein oder aus (die Namen landen im Sheet). Semester und ihre Sheets
/// verwalten nur Admins: fünfmal schnell auf den Titel tippen öffnet die
/// Admin-Anmeldung und danach die Verwaltung.
class PlanungScreen extends StatefulWidget {
  const PlanungScreen({super.key});

  @override
  State<PlanungScreen> createState() => _PlanungScreenState();
}

class _PlanungScreenState extends State<PlanungScreen> {
  PlanungDaten? _daten;

  /// Zuletzt geladene Semester, damit man auch bei einem Ladefehler des
  /// gewählten Semesters zu einem anderen wechseln kann.
  List<PlanungSemester> _semester = const [];

  /// Vom Nutzer gewähltes Semester; `null` zeigt das neuste.
  int? _semesterId;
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
      final daten = await context.read<PlanungService>().load(
        semester: _semesterId,
      );
      if (!mounted) return;
      setState(() {
        _daten = daten;
        _semester = daten.semester;
      });
    } on UnauthorizedException {
      return;
    } catch (e) {
      if (!mounted) return;
      // Das gewählte Semester wurde inzwischen entfernt: das neuste zeigen.
      if (e is ApiException &&
          e.message == 'not_found' &&
          _semesterId != null) {
        _semesterId = null;
        return _load();
      }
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
        'taken' => 'planung.error_taken',
        'not_found' => 'planung.error_gone',
        _ => 'planung.error_save',
      };
      messenger.showSnackBar(SnackBar(content: Text(i18n.t(key))));
      if (code == 'not_found' || code == 'taken') await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const int _tapsNeeded = 5;
  static const Duration _tapWindow = Duration(seconds: 2);
  int _titleTaps = 0;
  DateTime _lastTap = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _onTitleTap() async {
    final now = DateTime.now();
    _titleTaps = now.difference(_lastTap) > _tapWindow ? 1 : _titleTaps + 1;
    _lastTap = now;
    if (_titleTaps < _tapsNeeded) return;
    _titleTaps = 0;
    if (!context.read<LagerService>().isAdmin) {
      final ok = await showAdminLoginDialog(context);
      if (ok != true || !mounted) return;
    }
    await context.push(Routes.planungAdmin);
    if (mounted) await _load();
  }

  Future<void> _selectSemester(int id) async {
    if (_busy || id == (_daten?.aktiv ?? _semesterId)) return;
    _semesterId = id;
    setState(() => _daten = null);
    await _load();
  }

  Future<void> _eintragen(PlanungTermin t, PlanungRolle rolle) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: _lastName, termin: t),
    );
    if (name == null || name.trim().isEmpty) return;
    _lastName = name.trim();
    await _change((s) => s.eintragen(_daten!.aktiv!, t.id, rolle, name.trim()));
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

  Future<void> _austragen(
    PlanungTermin t,
    PlanungRolle rolle,
    String name,
  ) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.remove_person_title'),
      i18n.t('planung.remove_person_text', {
        'name': name,
        'termin': planungDateLabel(i18n, t.datum),
      }),
    );
    if (ok) {
      await _change((s) => s.austragen(_daten!.aktiv!, t.id, rolle, name));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('planung.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      onTitleTap: _onTitleTap,
      padBody: true,
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          _buildSemesterChips(_semester, _semesterId),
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
    final daten = _daten;
    if (daten == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final termine = daten.termine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSemesterChips(daten.semester, daten.aktiv),
        if (termine.isEmpty)
          Text(
            context.t('planung.empty'),
            key: const Key('planung-empty'),
            textAlign: TextAlign.center,
          ),
        for (final t in termine) ...[
          _buildTermin(context, t),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  /// Auswahl des Semesters; erst ab zwei Semestern sichtbar.
  Widget _buildSemesterChips(List<PlanungSemester> semester, int? aktiv) {
    if (semester.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in semester)
            ChoiceChip(
              key: Key('planung-semester-${s.id}'),
              label: Text(s.name),
              selected: s.id == (aktiv ?? semester.first.id),
              onSelected: (_) => _selectSemester(s.id),
            ),
        ],
      ),
    );
  }

  Widget _buildTermin(BuildContext context, PlanungTermin t) {
    final datum = Text(
      planungDateLabel(context.watch<I18n>(), t.datum),
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
    );
    if (t.hinweis) {
      return Container(
        key: Key('planung-termin-${t.id}'),
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            datum,
            Text(t.titel, style: const TextStyle(color: AppColors.muted)),
            if (t.bemerkung.isNotEmpty)
              Text(t.bemerkung, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      );
    }
    final status = switch ((t.haupt.isEmpty, t.hilfs.isEmpty)) {
      (false, false) => 'planung.status_complete',
      (true, false) => 'planung.status_missing_haupt',
      (false, true) => 'planung.status_missing_hilfs',
      (true, true) => 'planung.status_missing_both',
    };
    return Container(
      key: Key('planung-termin-${t.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(
            color: t.besetzt ? AppColors.success : AppColors.error,
            width: 4,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          datum,
          if (t.bemerkung.isNotEmpty)
            Text(t.bemerkung, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 4),
          Text(
            context.t(status),
            key: Key('planung-status-${t.id}'),
            style: TextStyle(
              color: t.besetzt ? AppColors.success : AppColors.error,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          for (final rolle in PlanungRolle.values) _buildStelle(t, rolle),
        ],
      ),
    );
  }

  /// Eine Stelle (Haupt- oder Hilfsleitung): Name zum Austragen oder Knopf zum Eintragen.
  Widget _buildStelle(PlanungTermin t, PlanungRolle rolle) {
    final name = t.name(rolle);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${context.t('planung.role_${rolle.api}')}:'),
          if (name.isNotEmpty)
            InputChip(
              key: Key('planung-person-${t.id}-${rolle.api}'),
              label: Text(name),
              onDeleted: _busy ? null : () => _austragen(t, rolle, name),
              deleteButtonTooltipMessage: context.t('common.remove'),
            )
          else
            ActionChip(
              key: Key('planung-eintragen-${t.id}-${rolle.api}'),
              avatar: const FaIcon(FontAwesomeIcons.userPlus, size: 14),
              label: Text(context.t('planung.sign_up')),
              onPressed: _busy ? null : () => _eintragen(t, rolle),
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
