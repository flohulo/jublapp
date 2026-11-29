import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/einkauf_service.dart';
import '../services/lager_service.dart';
import '../services/vorlage_service.dart';
import '../theme.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Gemeinsame Einkaufsliste: Artikel hinzufügen, abhaken und löschen.
///
/// Mit [vorlageId] (Link eines Schubladen-Codes, `/einkauf?vorlage=3`) fragt
/// die Seite nach, ob der Artikel des Codes auf die Liste soll.
///
/// Fünfmal schnell auf den Titel tippen öffnet die Admin-Anmeldung zur
/// Verwaltung der Schubladen-Codes (wie bei den Lagern).
class EinkaufScreen extends StatefulWidget {
  const EinkaufScreen({super.key, this.vorlageId});

  final int? vorlageId;

  @override
  State<EinkaufScreen> createState() => _EinkaufScreenState();
}

class _EinkaufScreenState extends State<EinkaufScreen> {
  final _artikel = TextEditingController();
  final _menge = TextEditingController();
  final _artikelFocus = FocusNode();

  List<EinkaufArtikel>? _items;
  bool _failed = false;
  String? _errorCode;
  bool _busy = false;
  String? _artikelError;

  static const int _tapsNeeded = 5;
  static const Duration _tapWindow = Duration(seconds: 2);
  int _titleTaps = 0;
  DateTime _lastTap = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    final vorlageId = widget.vorlageId;
    _load().then((_) {
      if (vorlageId != null && mounted) _scan(vorlageId);
    });
  }

  @override
  void dispose() {
    _artikel.dispose();
    _menge.dispose();
    _artikelFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _errorCode = null;
    });
    try {
      final items = await context.read<EinkaufService>().load();
      if (!mounted) return;
      setState(() => _items = items);
    } on UnauthorizedException {
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _errorCode = e is ApiException ? e.detail : null;
      });
    }
  }

  /// Führt eine Änderung aus und lädt danach die Liste neu. Fehler erscheinen
  /// als Snackbar, die Liste bleibt stehen.
  Future<void> _change(Future<void> Function(EinkaufService) action) async {
    if (_busy) return;
    final service = context.read<EinkaufService>();
    final messenger = ScaffoldMessenger.of(context);
    final i18n = context.read<I18n>();
    setState(() => _busy = true);
    try {
      await action(service);
      await _load();
    } on UnauthorizedException {
      return;
    } catch (e) {
      final key = e is ApiException && e.message == 'list_full'
          ? 'einkauf.error_full'
          : 'einkauf.error_save';
      messenger.showSnackBar(SnackBar(content: Text(i18n.t(key))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Schubladen-Code gescannt: Artikel laden, nachfragen, dann hinzufügen.
  Future<void> _scan(int id) async {
    final i18n = context.read<I18n>();
    final messenger = ScaffoldMessenger.of(context);
    EinkaufVorlage vorlage;
    try {
      vorlage = await context.read<VorlageService>().load(id);
    } on UnauthorizedException {
      return;
    } catch (e) {
      final key = e is ApiException && e.message == 'not_found'
          ? 'einkauf.scan_unknown'
          : 'einkauf.scan_failed';
      messenger.showSnackBar(SnackBar(content: Text(i18n.t(key))));
      return;
    }
    if (!mounted) return;
    final schonOffen = (_items ?? const <EinkaufArtikel>[]).any(
      (a) =>
          !a.erledigt &&
          a.artikel.toLowerCase() == vorlage.artikel.toLowerCase(),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('einkauf-scan-dialog'),
        title: Text(i18n.t('einkauf.scan_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vorlage.menge.isEmpty
                  ? i18n.t('einkauf.scan_text', {'artikel': vorlage.artikel})
                  : i18n.t('einkauf.scan_text_amount', {
                      'artikel': vorlage.artikel,
                      'menge': vorlage.menge,
                    }),
            ),
            if (schonOffen) ...[
              const SizedBox(height: 12),
              Text(
                i18n.t('einkauf.scan_already'),
                key: const Key('einkauf-scan-already'),
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(i18n.t('common.cancel')),
          ),
          FilledButton(
            key: const Key('einkauf-scan-add'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(i18n.t('einkauf.add')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    var added = false;
    await _change((s) async {
      await s.add(vorlage.artikel, vorlage.menge);
      added = true;
    });
    if (added) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            i18n.t('einkauf.scan_added', {'artikel': vorlage.artikel}),
          ),
        ),
      );
    }
  }

  Future<void> _onTitleTap() async {
    final now = DateTime.now();
    _titleTaps = now.difference(_lastTap) > _tapWindow ? 1 : _titleTaps + 1;
    _lastTap = now;
    if (_titleTaps < _tapsNeeded) return;
    _titleTaps = 0;
    if (!context.read<LagerService>().isAdmin) {
      final ok = await showAdminLoginDialog(context);
      if (ok != true || !mounted) return;
    }
    await context.push(Routes.einkaufAdmin);
  }

  Future<void> _add() async {
    final artikel = _artikel.text.trim();
    if (artikel.isEmpty) {
      final message = context.read<I18n>().t('einkauf.error_item');
      setState(() => _artikelError = message);
      return;
    }
    setState(() => _artikelError = null);
    final menge = _menge.text.trim();
    await _change((s) => s.add(artikel, menge));
    if (!mounted) return;
    _artikel.clear();
    _menge.clear();
    _artikelFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('einkauf.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      onTitleTap: _onTitleTap,
      padBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAddRow(context),
          const SizedBox(height: 20),
          _buildList(context),
        ],
      ),
    );
  }

  Widget _buildAddRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: const Key('einkauf-artikel'),
            controller: _artikel,
            focusNode: _artikelFocus,
            textInputAction: TextInputAction.next,
            maxLength: 100,
            buildCounter: _noCounter,
            decoration: jublaInputDecoration(
              hint: context.t('einkauf.placeholder_item'),
              errorText: _artikelError,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 100,
          child: TextField(
            key: const Key('einkauf-menge'),
            controller: _menge,
            maxLength: 40,
            buildCounter: _noCounter,
            onSubmitted: (_) => _add(),
            decoration: jublaInputDecoration(
              hint: context.t('einkauf.placeholder_amount'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('einkauf-add'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: const RoundedRectangleBorder(),
            ),
            onPressed: _busy ? null : _add,
            child: Semantics(
              label: context.t('einkauf.add'),
              child: const FaIcon(FontAwesomeIcons.plus, size: 16),
            ),
          ),
        ),
      ],
    );
  }

  static Widget? _noCounter(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) => null;

  Widget _buildList(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          Text(context.t('einkauf.load_error'), textAlign: TextAlign.center),
          if (_errorCode != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('einkauf.error_code', {'code': _errorCode}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('einkauf-retry'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: _load,
            child: Text(context.t('einkauf.retry')),
          ),
        ],
      );
    }
    final items = _items;
    if (items == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (items.isEmpty) {
      return Text(
        context.t('einkauf.empty'),
        key: const Key('einkauf-empty'),
        textAlign: TextAlign.center,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Material(
            color: Colors.white,
            child: CheckboxListTile(
              key: Key('einkauf-item-${item.id}'),
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              value: item.erledigt,
              onChanged: _busy
                  ? null
                  : (v) => _change((s) => s.setDone(item.id, v ?? false)),
              title: Text(
                item.artikel,
                style: item.erledigt
                    ? const TextStyle(
                        decoration: TextDecoration.lineThrough,
                        color: AppColors.muted,
                      )
                    : null,
              ),
              subtitle: item.menge.isEmpty ? null : Text(item.menge),
              secondary: IconButton(
                key: Key('einkauf-delete-${item.id}'),
                tooltip: context.t('common.remove'),
                icon: const FaIcon(FontAwesomeIcons.trashCan, size: 16),
                onPressed: _busy
                    ? null
                    : () => _change((s) => s.remove(item.id)),
              ),
            ),
          ),
      ],
    );
  }
}
