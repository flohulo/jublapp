import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../theme.dart';

/// Kompakter Sprachwechsler: ein Button mit Globus und aktuellem Kürzel,
/// der ein Menü mit den ausgeschriebenen Sprachen öffnet. Der Wechsel wirkt
/// sofort (ohne Neuladen).
class LangSwitcher extends StatelessWidget {
  const LangSwitcher({super.key, this.dark = false});

  /// `true` für helle Hintergründe (Login), sonst weiss auf Rot.
  final bool dark;

  /// Schlüssel des Menü-Buttons (für Tests).
  static const Key menuKey = ValueKey('lang-menu');

  @override
  Widget build(BuildContext context) {
    final i18n = context.watch<I18n>();
    final color = dark ? AppColors.textDark : Colors.white;
    return PopupMenuButton<String>(
      key: menuKey,
      tooltip: i18n.t('lang.label'),
      initialValue: i18n.lang,
      position: PopupMenuPosition.under,
      onSelected: (lang) => context.read<I18n>().setLanguage(lang),
      itemBuilder: (context) => [
        for (final lang in I18n.supported)
          PopupMenuItem<String>(
            value: lang,
            child: Row(
              children: [
                Expanded(child: Text(i18n.t('lang.$lang'))),
                if (lang == i18n.lang)
                  const FaIcon(
                    FontAwesomeIcons.check,
                    size: 14,
                    color: AppColors.primary,
                  ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(FontAwesomeIcons.globe, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              i18n.lang.toUpperCase(),
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}
