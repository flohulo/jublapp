import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../router.dart';
import '../widgets/menu_widgets.dart';
import '../widgets/page_scaffold.dart';

class GruppenstundeScreen extends StatelessWidget {
  const GruppenstundeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('gruppenstunde.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.overview),
      body: MenuGrid(
        children: [
          MenuCard(
            icon: FontAwesomeIcons.handFist,
            label: context.t('gruppenstunde.card_strike'),
            onTap: () => context.push(Routes.strike),
          ),
          MenuCard(
            icon: FontAwesomeIcons.triangleExclamation,
            label: context.t('gruppenstunde.card_ereignis'),
            onTap: () => context.push(Routes.ereignis),
          ),
          MenuCard(
            icon: FontAwesomeIcons.clipboardList,
            label: context.t('gruppenstunde.card_rapport'),
            onTap: () => context.push(Routes.rapport),
          ),
          if (AppConfig.testFunctions)
            MenuCard(
              icon: FontAwesomeIcons.calendarCheck,
              label: context.t('gruppenstunde.card_planung'),
              onTap: () => context.push(Routes.planung),
            ),
          if (AppConfig.testFunctions)
            MenuCard(
              icon: FontAwesomeIcons.envelope,
              label: context.t('gruppenstunde.card_praesident'),
              onTap: () => context.push(Routes.praesident),
            ),
          MenuCard(
            icon: FontAwesomeIcons.cartShopping,
            label: context.t('gruppenstunde.card_einkauf'),
            onTap: () => context.push(Routes.einkauf),
          ),
          MenuCard(
            icon: FontAwesomeIcons.cloudSun,
            label: context.t('gruppenstunde.card_wetter'),
            onTap: () => context.push(Routes.weather),
          ),
        ],
      ),
    );
  }
}
