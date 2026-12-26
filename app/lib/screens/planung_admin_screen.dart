import 'package:material_ui/material_ui.dart';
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

/// Leiterplanung verwalten (nur mit Admin-Anmeldung): je Semester den Link zum
/// Google Sheet mit den Gruppenstunden festlegen oder entfernen.
class PlanungAdminScreen extends StatefulWidget {
  const PlanungAdminScreen({super.key});

  @override
  State<PlanungAdminScreen> createState() => _PlanungAdminScreenState();
}

class _PlanungAdminScreenState extends State<PlanungAdminScreen> {
  List<PlanungSemester>? _semester;
  String _konto = '';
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.i18n.t(key))));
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
          'invalid_link' => 'planung.error_link',
          'invalid_name' => 'planung.error_name',
          'sheet_unreachable' => 'planung.error_sheet',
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
    ({List<PlanungSemester> semester, String konto})? result;
    final ok = await _run(() async => result = await service.loadSemester());
    if (!mounted) return;
    setState(() {
      if (ok && result != null) {
        _semester = result!.semester;
        _konto = result!.konto;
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
    final result = await showDialog<_NeuesSemester>(
      context: context,
      builder: (_) => const _SemesterDialog(),
    );
    if (result == null || !mounted) return;
    final service = context.read<PlanungService>();
    final ok = await _run(
      () => service.addSemester(name: result.name, link: result.link),
    );
    if (ok) await _load();
  }

  Future<void> _delete(PlanungSemester s) async {
    final i18n = context.read<I18n>();
    final ok = await _confirm(
      i18n.t('planung.delete_title'),
      i18n.t('planung.delete_text', {'name': s.name}),
      const Key('planung-admin-confirm'),
    );
    if (!ok || !mounted) return;
    final service = context.read<PlanungService>();
    if (await _run(() => service.removeSemester(s.id))) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final semester = _semester;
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
          if (_konto.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('planung.admin_konto', {'konto': _konto}),
              key: const Key('planung-admin-konto'),
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('planung-add-semester'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: isAdmin ? _add : null,
            icon: const FaIcon(FontAwesomeIcons.plus, size: 16),
            label: Text(context.t('planung.add_semester')),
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
          ] else if (semester == null)
            const Center(child: CircularProgressIndicator())
          else if (semester.isEmpty)
            Text(
              context.t('planung.admin_empty'),
              key: const Key('planung-admin-empty'),
              textAlign: TextAlign.center,
            )
          else
            for (final s in semester)
              Card(
                key: Key('planung-admin-row-${s.id}'),
                child: ListTile(
                  title: Text(s.name),
                  trailing: IconButton(
                    key: Key('planung-delete-${s.id}'),
                    tooltip: context.t('planung.delete_title'),
                    onPressed: () => _delete(s),
                    icon: const FaIcon(FontAwesomeIcons.trash, size: 16),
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

class _NeuesSemester {
  const _NeuesSemester(this.name, this.link);
  final String name;
  final String link;
}

class _SemesterDialog extends StatefulWidget {
  const _SemesterDialog();

  @override
  State<_SemesterDialog> createState() => _SemesterDialogState();
}

class _SemesterDialogState extends State<_SemesterDialog> {
  final _name = TextEditingController();
  final _link = TextEditingController();
  String? _nameError;
  String? _linkError;

  @override
  void dispose() {
    _name.dispose();
    _link.dispose();
    super.dispose();
  }

  void _ok() {
    final i18n = context.read<I18n>();
    final link = _link.text.trim();
    setState(() {
      _nameError = _name.text.trim().isEmpty
          ? i18n.t('planung.error_name')
          : null;
      _linkError = link.startsWith('https://docs.google.com/spreadsheets/d/')
          ? null
          : i18n.t('planung.error_link');
    });
    if (_nameError != null || _linkError != null) return;
    Navigator.pop(context, _NeuesSemester(_name.text.trim(), link));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('planung.add_semester')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FormGroup(
              label: context.t('planung.label_semester'),
              child: JublaTextField(
                fieldKey: const Key('planung-semester-name'),
                controller: _name,
                hint: context.t('planung.placeholder_semester'),
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 16),
            FormGroup(
              label: context.t('planung.label_link'),
              child: JublaTextField(
                fieldKey: const Key('planung-semester-link'),
                controller: _link,
                hint: context.t('planung.placeholder_link'),
                keyboardType: TextInputType.url,
                errorText: _linkError,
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
          key: const Key('planung-semester-ok'),
          onPressed: _ok,
          child: Text(context.t('common.save')),
        ),
      ],
    );
  }
}
