import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/vorlage_service.dart';
import '../theme.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/scan_dialog.dart';

/// Schubladen-Code ohne Anmeldung (`/schublade?vorlage=7`).
///
/// Der Router schickt nicht angemeldete Personen mit einem Code-Link hierher.
/// Erlaubt der Code das Hinzufügen ohne Anmeldung, fragt die Seite nach und
/// zeigt danach eine Erfolgsmeldung (ohne Einblick in die Liste). Verlangt der
/// Code die Anmeldung, geht es zum PIN und danach zurück zum Code.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.vorlageId});

  final int? vorlageId;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

enum _ScanState { loading, asking, cancelled, added, failed }

class _ScanScreenState extends State<ScanScreen> {
  _ScanState _state = _ScanState.loading;
  String _messageKey = 'einkauf.scan_failed';
  EinkaufVorlage? _vorlage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _toLogin(int id) {
    context.go(
      Uri(
        path: Routes.login,
        queryParameters: {
          Routes.fromParam: '${Routes.einkauf}?${Routes.vorlageParam}=$id',
        },
      ).toString(),
    );
  }

  void _fail(String key) {
    if (!mounted) return;
    setState(() {
      _state = _ScanState.failed;
      _messageKey = key;
    });
  }

  Future<void> _start() async {
    final id = widget.vorlageId;
    if (id == null) return _fail('einkauf.scan_unknown');
    final service = context.read<VorlageService>();
    EinkaufVorlage vorlage;
    try {
      vorlage = await service.scanLoad(id);
    } on LoginRequiredException {
      if (mounted) _toLogin(id);
      return;
    } catch (e) {
      return _fail(
        e is ApiException && e.message == 'not_found'
            ? 'einkauf.scan_unknown'
            : 'einkauf.scan_failed',
      );
    }
    if (!mounted) return;
    setState(() {
      _vorlage = vorlage;
      _state = _ScanState.asking;
    });
    final menge = await showScanDialog(context, vorlage);
    if (!mounted) return;
    if (menge == null) {
      setState(() => _state = _ScanState.cancelled);
      return;
    }
    try {
      await service.scanAdd(id, menge: vorlage.mengeFrei ? menge : null);
      if (mounted) setState(() => _state = _ScanState.added);
    } on LoginRequiredException {
      if (mounted) _toLogin(id);
    } catch (e) {
      _fail(
        e is ApiException && e.message == 'list_full'
            ? 'einkauf.error_full'
            : 'einkauf.error_save',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final artikel = _vorlage?.artikel ?? '';
    final (icon, color, text) = switch (_state) {
      _ScanState.loading => (null, AppColors.muted, ''),
      _ScanState.asking => (
        FontAwesomeIcons.cartShopping,
        AppColors.primary,
        artikel,
      ),
      _ScanState.added => (
        FontAwesomeIcons.circleCheck,
        AppColors.success,
        context.t('einkauf.scan_added_public', {'artikel': artikel}),
      ),
      _ScanState.cancelled => (
        FontAwesomeIcons.circleXmark,
        AppColors.muted,
        context.t('einkauf.scan_cancelled'),
      ),
      _ScanState.failed => (
        FontAwesomeIcons.triangleExclamation,
        AppColors.error,
        context.t(_messageKey),
      ),
    };
    return PageScaffold(
      title: context.t('einkauf.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.login),
      padBody: true,
      body: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: icon == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(icon, size: 60, color: color),
                    const SizedBox(height: 20),
                    Text(
                      text,
                      key: const Key('scan-result'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
