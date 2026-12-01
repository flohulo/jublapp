import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import 'lang_switcher.dart';
import 'desktop_shortcuts.dart';
import 'logout_dialog.dart';

/// Seitenleiste der Computer-Ansicht: Navigation zu den Hauptbereichen,
/// Sprachwahl und Abmelden.
class DesktopSidebar extends StatelessWidget {
  const DesktopSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    return SizedBox(
      width: AppTheme.sidebarWidth,
      child: ColoredBox(
        color: AppColors.primary,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Text(
                  'JUBL(A)PP',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              _NavItem(
                icon: const Icon(Icons.home),
                label: context.t('uebersicht.title'),
                selected: path == Routes.overview,
                onTap: () => context.go(Routes.overview),
                tooltip: DesktopShortcuts.hintFor(context, Routes.overview),
              ),
              _NavItem(
                icon: const FaIcon(FontAwesomeIcons.peopleGroup),
                label: context.t('gruppenstunde.title'),
                selected: const [
                  Routes.groupHour,
                  Routes.strike,
                  Routes.ereignis,
                  Routes.praesident,
                  Routes.weather,
                  Routes.einkauf,
                  Routes.einkaufAdmin,
                  Routes.rapport,
                ].contains(path),
                onTap: () => context.go(Routes.groupHour),
                tooltip: DesktopShortcuts.hintFor(context, Routes.groupHour),
              ),
              _NavItem(
                icon: const FaIcon(FontAwesomeIcons.link),
                label: context.t('links.title'),
                selected: path == Routes.links || path == Routes.feedback,
                onTap: () => context.go(Routes.links),
                tooltip: DesktopShortcuts.hintFor(context, Routes.links),
              ),
              _NavItem(
                icon: const FaIcon(FontAwesomeIcons.campground),
                label: context.t('lager.title'),
                selected: path == Routes.lager,
                onTap: () => context.go(Routes.lager),
                tooltip: DesktopShortcuts.hintFor(context, Routes.lager),
              ),
              const Spacer(),
              if (DesktopShortcuts.enabled)
                _NavItem(
                  icon: const FaIcon(FontAwesomeIcons.keyboard),
                  label: context.t('shortcuts.title'),
                  selected: false,
                  tooltip: 'F1',
                  onTap: () => showShortcutsDialog(context),
                ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LangSwitcher(),
              ),
              _NavItem(
                icon: const FaIcon(FontAwesomeIcons.rightFromBracket),
                label: context.t('common.logout'),
                selected: false,
                onTap: () async {
                  final auth = context.read<AuthService>();
                  final router = GoRouter.of(context);
                  if (!await confirmLogout(context)) return;
                  await auth.logout();
                  router.go(Routes.login);
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tooltip,
  });

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final item = Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            hoverColor: Colors.white12,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: IconTheme(
                      data: IconThemeData(
                        size: 18,
                        color: selected ? AppColors.primary : Colors.white,
                      ),
                      child: icon,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: selected ? AppColors.primary : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final hint = tooltip;
    return hint == null
        ? item
        : Tooltip(
            message: hint,
            waitDuration: const Duration(milliseconds: 600),
            child: item,
          );
  }
}
