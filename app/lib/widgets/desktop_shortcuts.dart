import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import 'app_menu_bar.dart';

/// Tastenkürzel und Menüleiste der Windows-App (Navigation, Zurück, Hilfe;
/// die Menüleiste erscheint mit der Alt-Taste). Im Browser fehlen sie, weil
/// sie dort mit den Kürzeln des Browsers kollidieren würden.
class DesktopShortcuts extends StatefulWidget {
  const DesktopShortcuts({super.key, required this.child});

  final Widget child;

  /// Nur in der Windows-App aktiv.
  static bool get enabled =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Hauptbereiche in der Reihenfolge der Seitenleiste (Strg+1 bis Strg+4).
  static const sections = [
    Routes.overview,
    Routes.groupHour,
    Routes.links,
    Routes.lager,
  ];

  static const _digitKeys = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
  ];

  /// Kurzbeschriftung für den Tooltip, z. B. `Strg+2`, oder `null` ohne
  /// Tastenkürzel.
  static String? hintFor(BuildContext context, String route) {
    final index = sections.indexOf(route);
    if (!enabled || index < 0) return null;
    return '${context.t('shortcuts.key_ctrl')}+${index + 1}';
  }

  @override
  State<DesktopShortcuts> createState() => _DesktopShortcutsState();
}

class _DesktopShortcutsState extends State<DesktopShortcuts> {
  final _focus = FocusNode(debugLabel: 'desktop-shortcuts');
  bool _menuVisible = false;
  bool _altAlone = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _setMenu(bool visible) {
    setState(() => _menuVisible = visible);
    if (!visible) _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final isAlt =
        event.logicalKey == LogicalKeyboardKey.altLeft ||
        event.logicalKey == LogicalKeyboardKey.altRight;
    if (event is KeyDownEvent) {
      _altAlone = isAlt;
      if (event.logicalKey == LogicalKeyboardKey.escape && _menuVisible) {
        _setMenu(false);
        return KeyEventResult.handled;
      }
    } else if (event is KeyUpEvent && isAlt && _altAlone) {
      // Alt allein gedrückt und losgelassen: Menüleiste ein- oder ausblenden.
      _altAlone = false;
      _setMenu(!_menuVisible);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (!DesktopShortcuts.enabled) return widget.child;
    const sections = DesktopShortcuts.sections;
    // CallbackShortcuts muss über dem Fokusknoten liegen, damit es die
    // Tasten erhält, solange nichts anderes den Fokus hat.
    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < sections.length; i++)
          SingleActivator(DesktopShortcuts._digitKeys[i], control: true): () =>
              context.go(sections[i]),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () {
          if (context.canPop()) context.pop();
        },
        const SingleActivator(LogicalKeyboardKey.f1): () =>
            showShortcutsDialog(context),
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_menuVisible) AppMenuBar(onDone: () => _setMenu(false)),
            Expanded(child: widget.child),
          ],
        ),
      ),
    );
  }
}

/// Zeigt eine Übersicht aller Tastenkürzel.
Future<void> showShortcutsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const ShortcutsDialog(),
  );
}

class ShortcutsDialog extends StatelessWidget {
  const ShortcutsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.t('shortcuts.key_ctrl');
    final alt = context.t('shortcuts.key_alt');
    final rows = [
      ('$ctrl+1', context.t('uebersicht.title')),
      ('$ctrl+2', context.t('gruppenstunde.title')),
      ('$ctrl+3', context.t('links.title')),
      ('$ctrl+4', context.t('lager.title')),
      ('$alt+←', context.t('shortcuts.back')),
      ('F1', context.t('shortcuts.title')),
    ];
    return AlertDialog(
      key: const Key('shortcuts-dialog'),
      title: Text(context.t('shortcuts.title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (keys, label) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      keys,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(child: Text(label)),
                ],
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.close')),
        ),
      ],
    );
  }
}
