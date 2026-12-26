import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/lager_service.dart';
import '../theme.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/page_scaffold.dart';

/// Lager verwalten (nur mit Admin-Anmeldung): anlegen, ändern, aufschalten,
/// löschen. Die Daten liegen in Netlify DB.
class LagerAdminScreen extends StatefulWidget {
  const LagerAdminScreen({super.key});

  @override
  State<LagerAdminScreen> createState() => _LagerAdminScreenState();
}

class _LagerAdminScreenState extends State<LagerAdminScreen> {
  List<Lager>? _lager;
  bool _failed = false;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    if (context.read<LagerService>().isAdmin) {
      _load();
    } else {
      // Direktaufruf ohne Admin-Anmeldung: zurück zur Lager-Seite.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
  }

  /// Zurück zur Lager-Seite. Per pop, damit diese nach der Verwaltung ihre Liste
  /// neu vom Server lädt; ohne Seite darunter (Direktaufruf) per go.
  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.lager);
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
          'invalid_name' => 'lager.admin_error_name',
          'invalid_url' => 'lager.admin_error_url',
          _ => 'lager.admin_error_save',
        });
        return false;
      } catch (_) {
        if (mounted) _toast('lager.admin_error_save');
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
    final service = context.read<LagerService>();
    List<Lager>? result;
    final ok = await _run(() async => result = await service.loadAll());
    if (!mounted) return;
    setState(() {
      if (ok) {
        _lager = result;
      } else {
        _failed = true;
      }
    });
  }

  Future<void> _toggle(Lager l, bool aktiv) async {
    final service = context.read<LagerService>();
    if (await _run(() => service.update(l.id, aktiv: aktiv))) await _load();
  }

  Future<void> _edit([Lager? existing]) async {
    final result = await showDialog<_LagerInput>(
      context: context,
      builder: (_) => _LagerFormDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    final service = context.read<LagerService>();
    final ok = await _run(
      () => existing == null
          ? service.create(
              name: result.name,
              padletUrl: result.url,
              aktiv: result.aktiv,
            )
          : service.update(
              existing.id,
              name: result.name,
              padletUrl: result.url,
              aktiv: result.aktiv,
            ),
    );
    if (ok) await _load();
  }

  Future<void> _delete(Lager l) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('lager-delete-dialog'),
        title: Text(context.t('lager.admin_delete')),
        content: Text(context.t('lager.admin_delete_confirm', {'name': l.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('common.cancel')),
          ),
          FilledButton(
            key: const Key('lager-delete-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(context.t('lager.admin_delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final service = context.read<LagerService>();
    if (await _run(() => service.remove(l.id))) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final lager = _lager;
    final isAdmin = context.read<LagerService>().isAdmin;
    return PageScaffold(
      title: context.t('lager.admin_title'),
      leadingTooltip: context.t('common.close'),
      onLeading: _close,
      padBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const Key('lager-add'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => _edit(),
            icon: const FaIcon(FontAwesomeIcons.plus, size: 16),
            label: Text(context.t('lager.admin_add')),
          ),
          const SizedBox(height: 12),
          if (!isAdmin)
            const SizedBox.shrink()
          else if (_failed) ...[
            Text(context.t('lager.load_error'), textAlign: TextAlign.center),
            if (_errorCode != null)
              SelectableText(
                context.t('lager.error_code', {'code': _errorCode}),
                key: const Key('lager-error-code'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ]
          else if (lager == null)
            const Center(child: CircularProgressIndicator())
          else if (lager.isEmpty)
            Text(
              context.t('lager.admin_empty'),
              key: const Key('lager-admin-empty'),
              textAlign: TextAlign.center,
            )
          else
            for (final l in lager)
              Card(
                key: Key('lager-row-${l.id}'),
                child: ListTile(
                  title: Text(l.name),
                  subtitle: Text(
                    l.padletUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  leading: Switch(
                    key: Key('lager-switch-${l.id}'),
                    value: l.aktiv,
                    onChanged: (v) => _toggle(l, v),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('lager-edit-${l.id}'),
                        tooltip: context.t('lager.admin_edit'),
                        onPressed: () => _edit(l),
                        icon: const FaIcon(FontAwesomeIcons.pen, size: 16),
                      ),
                      IconButton(
                        key: Key('lager-delete-${l.id}'),
                        tooltip: context.t('lager.admin_delete'),
                        onPressed: () => _delete(l),
                        icon: const FaIcon(FontAwesomeIcons.trash, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 20),
          TextButton(
            key: const Key('admin-logout'),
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

class _LagerInput {
  const _LagerInput(this.name, this.url, this.aktiv);
  final String name;
  final String url;
  final bool aktiv;
}

class _LagerFormDialog extends StatefulWidget {
  const _LagerFormDialog({this.existing});
  final Lager? existing;

  @override
  State<_LagerFormDialog> createState() => _LagerFormDialogState();
}

class _LagerFormDialogState extends State<_LagerFormDialog> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _url = TextEditingController(text: widget.existing?.padletUrl);
  late bool _aktiv = widget.existing?.aktiv ?? false;
  String? _errorKey;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final url = _url.text.trim();
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase() ?? '';
    if (name.isEmpty) {
      setState(() => _errorKey = 'lager.admin_error_name');
    } else if (uri?.scheme != 'https' ||
        (host != 'padlet.com' && !host.endsWith('.padlet.com'))) {
      setState(() => _errorKey = 'lager.admin_error_url');
    } else {
      Navigator.of(context).pop(_LagerInput(name, url, _aktiv));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('lager-form-dialog'),
      title: Text(
        context.t(
          widget.existing == null ? 'lager.admin_add' : 'lager.admin_edit',
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('lager-name'),
              controller: _name,
              decoration: InputDecoration(
                labelText: context.t('lager.admin_name'),
              ),
            ),
            TextField(
              key: const Key('lager-url'),
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: context.t('lager.admin_url'),
                hintText: 'https://padlet.com/embed/…',
              ),
            ),
            SwitchListTile(
              key: const Key('lager-aktiv'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('lager.admin_active')),
              value: _aktiv,
              onChanged: (v) => setState(() => _aktiv = v),
            ),
            if (_errorKey != null)
              Text(
                context.t(_errorKey!),
                key: const Key('lager-form-error'),
                style: const TextStyle(color: AppColors.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.cancel')),
        ),
        FilledButton(
          key: const Key('lager-save'),
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(context.t('common.save')),
        ),
      ],
    );
  }
}
