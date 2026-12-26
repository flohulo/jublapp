import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/lager_service.dart';
import '../services/platform_services.dart';
import '../theme.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/embedded_page.dart';
import '../widgets/page_scaffold.dart';

/// Lager-Seite: ein Padlet pro aktivem Lager. Im Web eingebettet, auf
/// Android/Windows wird es im Browser geöffnet.
///
/// Fünfmal schnell auf den Titel tippen öffnet die Admin-Anmeldung
/// (Netlify Identity) zur Lager-Verwaltung.
class LagerScreen extends StatefulWidget {
  const LagerScreen({super.key});

  @override
  State<LagerScreen> createState() => _LagerScreenState();
}

class _LagerScreenState extends State<LagerScreen> {
  static const int _tapsNeeded = 5;
  static const Duration _tapWindow = Duration(seconds: 2);

  List<Lager>? _lager;
  bool _failed = false;
  String? _errorCode;
  Lager? _selected;
  int _titleTaps = 0;
  bool _adminOpen = false;
  DateTime _lastTap = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _lager = null;
      _selected = null;
      _failed = false;
      _errorCode = null;
    });
    try {
      final lager = await context.read<LagerService>().loadActive();
      if (!mounted) return;
      setState(() {
        _lager = lager;
        // Mit nur einem Lager im Web gleich dessen Padlet zeigen.
        _selected = lager.length == 1 && embedSupported ? lager.single : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _errorCode = e is ApiException ? e.detail : null;
      });
    }
  }

  Future<void> _openExternal(Lager lager) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.i18n.t('common.open_failed');
    final opened = await context.read<UrlOpener>().open(
      Uri.parse(lager.padletUrl),
    );
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }

  void _select(Lager lager) {
    if (embedSupported) {
      setState(() => _selected = lager);
    } else {
      _openExternal(lager);
    }
  }

  Future<void> _onTitleTap() async {
    final now = DateTime.now();
    _titleTaps = now.difference(_lastTap) > _tapWindow ? 1 : _titleTaps + 1;
    _lastTap = now;
    if (_titleTaps < _tapsNeeded) return;
    _titleTaps = 0;

    // Das eingebettete Padlet (iframe) liegt im Web über dem Flutter-Bereich und
    // fängt Tipp- und Fokus-Ereignisse ab, sodass der Dialog nicht bedienbar ist.
    // Deshalb ausblenden, solange Dialog oder Verwaltung offen sind.
    setState(() => _adminOpen = true);
    try {
      final service = context.read<LagerService>();
      if (!service.isAdmin) {
        final ok = await showAdminLoginDialog(context);
        if (ok != true || !mounted) return;
      }
      await context.push(Routes.lagerAdmin);
      // Änderungen aus der Verwaltung gleich sehen: Liste neu vom Server holen.
      if (mounted) await _load();
    } finally {
      if (mounted) setState(() => _adminOpen = false);
    }
  }

  bool get _canGoBackToList =>
      _selected != null && (_lager?.length ?? 0) > 1;

  @override
  Widget build(BuildContext context) {
    final showEmbed = _selected != null && embedSupported;
    return PageScaffold(
      title: _selected?.name ?? context.t('lager.title'),
      leadingIcon: _canGoBackToList
          ? FontAwesomeIcons.arrowLeft
          : FontAwesomeIcons.xmark,
      leadingTooltip: _canGoBackToList
          ? context.t('lager.back')
          : context.t('common.close'),
      onLeading: _canGoBackToList
          ? () => setState(() => _selected = null)
          : () => context.go(Routes.overview),
      onTitleTap: _onTitleTap,
      fillBody: showEmbed,
      padBody: !showEmbed,
      body: showEmbed
          ? (_adminOpen
                ? const SizedBox.expand()
                : buildEmbed(_selected!.padletUrl))
          : _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          Text(context.t('lager.load_error'), textAlign: TextAlign.center),
          if (_errorCode != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('lager.error_code', {'code': _errorCode}),
              key: const Key('lager-error-code'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('lager-retry'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: _load,
            child: Text(context.t('lager.retry')),
          ),
        ],
      );
    }
    final lager = _lager;
    if (lager == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (lager.isEmpty) {
      return Text(
        context.t('lager.empty'),
        key: const Key('lager-empty'),
        textAlign: TextAlign.center,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!embedSupported) ...[
          Text(context.t('lager.native_hint'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
        ],
        for (final l in lager)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FilledButton.icon(
              key: Key('lager-item-${l.id}'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () => _select(l),
              icon: FaIcon(
                embedSupported
                    ? FontAwesomeIcons.tent
                    : FontAwesomeIcons.upRightFromSquare,
                size: 16,
              ),
              label: Text(l.name),
            ),
          ),
      ],
    );
  }
}
