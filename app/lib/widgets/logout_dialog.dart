import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';

/// Fragt nach, ob wirklich abgemeldet werden soll. `true` bei Bestätigung.
Future<bool> confirmLogout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => const LogoutDialog(),
  );
  return confirmed == true;
}

class LogoutDialog extends StatelessWidget {
  const LogoutDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('logout-dialog'),
      title: Text(context.t('common.logout_title')),
      content: Text(context.t('common.logout_text')),
      actions: [
        TextButton(
          key: const Key('logout-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.t('common.cancel')),
        ),
        FilledButton(
          key: const Key('logout-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(context.t('common.logout')),
        ),
      ],
    );
  }
}
