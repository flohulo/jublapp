import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../services/lager_service.dart';
import '../theme.dart';

/// Admin-Anmeldung (Netlify Identity). Gibt `true` zurück, wenn angemeldet.
Future<bool?> showAdminLoginDialog(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (_) => const _AdminLoginDialog(),
);

class _AdminLoginDialog extends StatefulWidget {
  const _AdminLoginDialog();

  @override
  State<_AdminLoginDialog> createState() => _AdminLoginDialogState();
}

class _AdminLoginDialogState extends State<_AdminLoginDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    final result = await context.read<LagerService>().adminLogin(
      _email.text,
      _password.text,
    );
    if (!mounted) return;
    switch (result) {
      case AdminLoginResult.success:
        // Passwort-Manager: Anmeldung abgeschlossen, Zugangsdaten speichern.
        TextInput.finishAutofillContext();
        Navigator.of(context).pop(true);
      case AdminLoginResult.invalid:
        setState(() {
          _busy = false;
          _errorKey = 'lager.admin_login_invalid';
        });
      case AdminLoginResult.failed:
        setState(() {
          _busy = false;
          _errorKey = 'lager.admin_login_failed';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('admin-login-dialog'),
      title: Text(context.t('lager.admin_login_title')),
      // Eine Autofill-Gruppe, damit Passwort-Manager E-Mail und Passwort als
      // zusammengehörige Anmeldung erkennen und ausfüllen können.
      content: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('admin-email'),
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              decoration: InputDecoration(
                labelText: context.t('lager.admin_email'),
              ),
            ),
            TextField(
              key: const Key('admin-password'),
              controller: _password,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: context.t('lager.admin_password'),
              ),
            ),
            if (_errorKey != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  context.t(_errorKey!),
                  key: const Key('admin-login-error'),
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('admin-cancel'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.t('common.cancel')),
        ),
        FilledButton(
          key: const Key('admin-submit'),
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(context.t('lager.admin_login_btn')),
        ),
      ],
    );
  }
}
