import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../router.dart';
import '../services/platform_services.dart';
import '../services/update_service.dart';
import 'desktop_shortcuts.dart';

/// Menüleiste der Windows-App. Erscheint oben, wenn man die Alt-Taste drückt,
/// und gibt direkten Zugang zu den Bereichen, den Links und der Hilfe.
class AppMenuBar extends StatefulWidget {
  const AppMenuBar({super.key, required this.onDone});

  /// Wird nach einer Auswahl aufgerufen; die Leiste soll sich dann schliessen.
  final VoidCallback onDone;

  @override
  State<AppMenuBar> createState() => _AppMenuBarState();
}

class _AppMenuBarState extends State<AppMenuBar> {
  final _firstMenu = FocusNode(debugLabel: 'menu-goto');

  @override
  void initState() {
    super.initState();
    // Tastatur-Bedienung: Pfeiltasten und Enter wirken sofort.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _firstMenu.requestFocus();
    });
  }

  @override
  void dispose() {
    _firstMenu.dispose();
    super.dispose();
  }

  void _go(String route) {
    context.go(route);
    widget.onDone();
  }

  Future<void> _open(String url, {bool sameTab = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.t('common.open_failed');
    final opener = context.read<UrlOpener>();
    widget.onDone();
    final opened = await opener.open(Uri.parse(url), sameTab: sameTab);
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }

  Future<void> _checkVersion() async {
    final messenger = ScaffoldMessenger.of(context);
    final service = context.read<UpdateService>();
    final i18n = context.read<I18n>();
    widget.onDone();
    final result = await service.checkNow();
    final version = service.available?.version ?? service.currentVersion;
    final text = switch (result) {
      UpdateCheckResult.available => i18n.t('update.available', {
        'version': version,
      }),
      UpdateCheckResult.upToDate => i18n.t('update.up_to_date', {
        'version': service.currentVersion,
      }),
      UpdateCheckResult.failed => i18n.t('update.check_failed'),
    };
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  void _about() {
    widget.onDone();
    showDialog<void>(context: context, builder: (_) => const _AboutDialog());
  }

  MenuItemButton _item(String label, VoidCallback onPressed, [String? hint]) {
    return MenuItemButton(
      onPressed: onPressed,
      trailingIcon: hint == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(hint, style: const TextStyle(color: Colors.black54)),
            ),
      child: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    String? hint(String route) => DesktopShortcuts.hintFor(context, route);
    return MenuBarTheme(
      data: const MenuBarThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(Colors.white),
          elevation: WidgetStatePropertyAll(2),
        ),
      ),
      child: MenuBar(
        key: const Key('app-menu-bar'),
        children: [
          SubmenuButton(
            focusNode: _firstMenu,
            menuChildren: [
              _item(
                context.t('uebersicht.title'),
                () => _go(Routes.overview),
                hint(Routes.overview),
              ),
              _item(
                context.t('gruppenstunde.title'),
                () => _go(Routes.groupHour),
                hint(Routes.groupHour),
              ),
              _item(
                context.t('links.title'),
                () => _go(Routes.links),
                hint(Routes.links),
              ),
              _item(
                context.t('lager.title'),
                () => _go(Routes.lager),
                hint(Routes.lager),
              ),
            ],
            child: Text(context.t('menu.goto')),
          ),
          SubmenuButton(
            menuChildren: [
              _item(context.t('links.jubla_wald'), () => _open(_waldUrl)),
              _item(context.t('links.jubla_zh'), () => _open(_zhUrl)),
              _item(context.t('links.jubla_ch'), () => _open(_chUrl)),
              _item(context.t('links.ecamp'), () => _open(_ecampUrl)),
            ],
            child: Text(context.t('links.title')),
          ),
          SubmenuButton(
            menuChildren: [
              _item(
                context.t('common.handbook'),
                () => _open(AppConfig.handbookUrl, sameTab: true),
              ),
              _item(
                context.t('common.privacy'),
                () => _open(AppConfig.privacyUrl, sameTab: true),
              ),
              _item(context.t('links.feedback'), () => _go(Routes.feedback)),
              _item(context.t('shortcuts.title'), () {
                widget.onDone();
                showShortcutsDialog(context);
              }, 'F1'),
              _item(context.t('menu.check_update'), _checkVersion),
              _item(context.t('menu.about'), _about),
            ],
            child: Text(context.t('menu.help')),
          ),
        ],
      ),
    );
  }

  static const _waldUrl = 'https://jubla-wald.ch';
  static const _zhUrl = 'https://jublazueri.ch';
  static const _chUrl = 'https://www.jubla.ch';
  static const _ecampUrl = 'https://app.ecamp3.ch/';
}

/// "Über die JUBL(A)PP": Kurzbeschreibung, Herausgeberin, Version, Build und
/// Link zu den Neuerungen.
class _AboutDialog extends StatelessWidget {
  const _AboutDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('about-dialog'),
      title: Text(context.t('menu.about')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('about.description')),
          const SizedBox(height: 12),
          Text(context.t('about.by')),
          const SizedBox(height: 12),
          Text(
            context.t('uebersicht.version', {
              'version': AppConfig.version,
              'build': AppConfig.buildNumber,
            }),
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final failed = context.t('common.open_failed');
            final opened = await context.read<UrlOpener>().open(
              Uri.parse(AppConfig.changelogUrl),
            );
            if (!opened) {
              messenger.showSnackBar(SnackBar(content: Text(failed)));
            }
          },
          child: Text(context.t('menu.changelog')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.close')),
        ),
      ],
    );
  }
}
