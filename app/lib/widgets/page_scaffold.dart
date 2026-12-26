import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import 'desktop_shortcuts.dart';
import 'desktop_sidebar.dart';
import 'lang_switcher.dart';

/// Rahmen jeder Seite: rote Kopfzeile mit Titel, Sprachwahl und Inhalt in
/// einer zentrierten Spalte (wie `.mobile-container` der PWA). Auf breiten
/// Fenstern (Computer) kommt links eine Seitenleiste mit der Navigation dazu.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.leadingIcon = FontAwesomeIcons.xmark,
    this.leadingTooltip,
    this.onLeading,
    this.action,
    this.onTitleTap,
    this.showLangSwitcher = false,
    this.padBody = false,
    this.fillBody = false,
    this.backgroundColor = AppColors.bgInner,
    this.busy = false,
  });

  final String title;
  final Widget body;
  final FaIconData leadingIcon;
  final String? leadingTooltip;
  final VoidCallback? onLeading;
  final Widget? action;

  /// Wird bei jedem Tipp auf den Titel aufgerufen (z. B. versteckter Zugang).
  final VoidCallback? onTitleTap;

  /// Sprachwahl in der Kopfzeile. Auf dem Handy nur auf der Übersicht (die
  /// Anmeldung hat ihre eigene); in der Computer-Ansicht steckt sie immer in
  /// der Seitenleiste.
  final bool showLangSwitcher;
  final bool padBody;

  /// Body füllt den restlichen Platz (ohne Scrollen), z. B. für eingebettete
  /// Seiten.
  final bool fillBody;
  final Color backgroundColor;

  /// Während des Sendens: halbtransparenter grauer Schleier über dem ganzen
  /// Bildschirm mit Ladebalken. Sperrt dabei alle Eingaben.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >= AppTheme.desktopBreakpoint &&
        context.watch<AuthService>().loggedIn;

    final page = Material(
      color: backgroundColor,
      elevation: 4,
      shadowColor: Colors.black26,
      child: Column(
        children: [
          _Header(
            title: title,
            leadingIcon: leadingIcon,
            leadingTooltip: leadingTooltip,
            onLeading: onLeading,
            action: action,
            onTitleTap: onTitleTap,
            // In der Computer-Ansicht steckt die Sprachwahl in der Seitenleiste.
            showLangSwitcher: showLangSwitcher && !wide,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: fillBody
                  ? SizedBox.expand(child: body)
                  : SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: padBody
                          ? const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 20,
                            )
                          : EdgeInsets.zero,
                      child: SizedBox(width: double.infinity, child: body),
                    ),
            ),
          ),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: AppColors.primary,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Scaffold(
            backgroundColor: AppColors.bgOuter,
            body: wide
                ? DesktopShortcuts(
                    child: Row(
                      children: [
                        const DesktopSidebar(),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: AppTheme.desktopContentWidth,
                              ),
                              child: page,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppTheme.maxContentWidth,
                      ),
                      child: page,
                    ),
                  ),
          ),
          if (busy) const _BusyOverlay(),
        ],
      ),
    );
  }
}

/// Heller, durchsichtiger Grauschleier mit Ladebalken über dem ganzen Bildschirm.
class _BusyOverlay extends StatelessWidget {
  const _BusyOverlay();

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const Key('busy-overlay'),
      fit: StackFit.expand,
      children: [
        // Fängt alle Tipps ab, solange gesendet wird.
        ModalBarrier(
          dismissible: false,
          color: Colors.grey.shade300.withValues(alpha: 0.7),
        ),
        const Center(
          child: SizedBox(
            width: 220,
            child: LinearProgressIndicator(
              minHeight: 6,
              borderRadius: BorderRadius.all(Radius.circular(3)),
              color: AppColors.primary,
              backgroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.leadingIcon,
    this.leadingTooltip,
    this.onLeading,
    this.action,
    this.onTitleTap,
    this.showLangSwitcher = true,
  });

  final String title;
  final FaIconData leadingIcon;
  final String? leadingTooltip;
  final VoidCallback? onLeading;
  final Widget? action;
  final VoidCallback? onTitleTap;
  final bool showLangSwitcher;

  /// Breite des Sprachmenüs; links wird gleich viel Platz freigehalten,
  /// damit der Titel mittig bleibt.
  static const double _langWidth = 88;

  @override
  Widget build(BuildContext context) {
    final double sideWidth = 48 + (showLangSwitcher ? _langWidth : 0.0);
    return ColoredBox(
      color: AppColors.primary,
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                SizedBox(
                  width: sideWidth,
                  height: 48,
                  child: onLeading == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            tooltip: leadingTooltip,
                            onPressed: onLeading,
                            icon: FaIcon(
                              leadingIcon,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                ),
                Expanded(
                  child: GestureDetector(
                    key: const Key('page-title'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onTitleTap,
                    child: Text(
                      'JUBL(A)PP\n$title',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: sideWidth,
                  height: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (showLangSwitcher) const LangSwitcher(),
                      SizedBox(width: 48, height: 48, child: action),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Weisses Symbol-Icon für die Kopfzeile (z. B. Speichern-Haken).
class HeaderAction extends StatelessWidget {
  const HeaderAction({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 24,
    this.spinning = false,
  });

  final FaIconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final bool spinning;

  @override
  Widget build(BuildContext context) {
    Widget iconWidget = FaIcon(icon, color: Colors.white, size: size);
    if (spinning) iconWidget = _Spin(child: iconWidget);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      disabledColor: Colors.white54,
      icon: iconWidget,
    );
  }
}

class _Spin extends StatefulWidget {
  const _Spin({required this.child});
  final Widget child;

  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _controller, child: widget.child);
}
