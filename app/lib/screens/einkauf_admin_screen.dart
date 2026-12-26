import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/file_saver.dart';
import '../services/lager_service.dart';
import '../services/qr_image.dart';
import '../services/vorlage_service.dart';
import '../theme.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/page_scaffold.dart';

/// Schubladen-Codes verwalten (nur mit Admin-Anmeldung): pro Artikel ein
/// QR-Code bzw. Link für einen NFC-Kleber. Wer ihn scannt, kann den Artikel
/// mit einem Tipp auf die Einkaufsliste setzen.
class EinkaufAdminScreen extends StatefulWidget {
  const EinkaufAdminScreen({super.key});

  @override
  State<EinkaufAdminScreen> createState() => _EinkaufAdminScreenState();
}

class _EinkaufAdminScreenState extends State<EinkaufAdminScreen> {
  List<EinkaufVorlage>? _vorlagen;
  bool _failed = false;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    if (context.read<LagerService>().isAdmin) {
      _load();
    } else {
      // Direktaufruf ohne Admin-Anmeldung: zurück zur Einkaufsliste.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.einkauf);
    }
  }

  void _toast(String key) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.i18n.t(key))));
  }

  /// Führt eine Admin-Aktion aus; bei abgelaufener Anmeldung erscheint die
  /// Anmeldung erneut und die Aktion läuft danach noch einmal.
  Future<bool> _run(Future<void> Function() action) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await action();
        return true;
      } on AdminExpiredException {
        if (!mounted) return false;
        _toast('lager.admin_session_expired');
        final ok = await showAdminLoginDialog(context);
        if (ok != true || !mounted) {
          if (mounted) _close();
          return false;
        }
      } on ApiException catch (e) {
        if (!mounted) return false;
        _errorCode = e.detail;
        _toast(switch (e.message) {
          'invalid_item' => 'einkauf.admin_error_item',
          'list_full' => 'einkauf.admin_error_full',
          _ => 'einkauf.admin_error_save',
        });
        return false;
      } catch (_) {
        if (mounted) _toast('einkauf.admin_error_save');
        return false;
      }
    }
    return false;
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _errorCode = null;
    });
    final service = context.read<VorlageService>();
    List<EinkaufVorlage>? result;
    final ok = await _run(() async => result = await service.loadAll());
    if (!mounted) return;
    setState(() {
      if (ok) {
        _vorlagen = result;
      } else {
        _failed = true;
      }
    });
  }

  Future<void> _edit([EinkaufVorlage? existing]) async {
    final result = await showDialog<VorlageInput>(
      context: context,
      builder: (_) => _VorlageFormDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    final service = context.read<VorlageService>();
    final ok = await _run(
      () => existing == null
          ? service.create(result)
          : service.update(existing.id, result),
    );
    if (ok) await _load();
  }

  Future<void> _delete(EinkaufVorlage v) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('einkauf.admin_delete')),
        content: Text(
          context.t('einkauf.admin_delete_confirm', {'artikel': v.artikel}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('common.cancel')),
          ),
          FilledButton(
            key: const Key('vorlage-delete-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(context.t('einkauf.admin_delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final service = context.read<VorlageService>();
    if (await _run(() => service.remove(v.id))) await _load();
  }

  /// Menge und Einstellungen in einer Zeile, z. B. „2 l · ohne Anmeldung“.
  Widget? _subtitle(BuildContext context, EinkaufVorlage v) {
    final parts = [
      if (v.menge.isNotEmpty) v.menge,
      if (v.ohneLogin) context.t('einkauf.admin_flag_ohne_login'),
      if (v.mengeFrei) context.t('einkauf.admin_flag_menge_frei'),
    ];
    return parts.isEmpty ? null : Text(parts.join(' · '));
  }

  Future<void> _showQr(EinkaufVorlage v) => showDialog<void>(
    context: context,
    builder: (_) => _QrDialog(vorlage: v),
  );

  @override
  Widget build(BuildContext context) {
    final vorlagen = _vorlagen;
    final isAdmin = context.read<LagerService>().isAdmin;
    return PageScaffold(
      title: context.t('einkauf.admin_title'),
      leadingTooltip: context.t('common.close'),
      onLeading: _close,
      padBody: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('einkauf.admin_intro'),
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('vorlage-add'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => _edit(),
            icon: const FaIcon(FontAwesomeIcons.plus, size: 16),
            label: Text(context.t('einkauf.admin_add')),
          ),
          const SizedBox(height: 12),
          if (!isAdmin)
            const SizedBox.shrink()
          else if (_failed) ...[
            Text(
              context.t('einkauf.admin_load_error'),
              textAlign: TextAlign.center,
            ),
            if (_errorCode != null)
              SelectableText(
                context.t('einkauf.error_code', {'code': _errorCode}),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ] else if (vorlagen == null)
            const Center(child: CircularProgressIndicator())
          else if (vorlagen.isEmpty)
            Text(
              context.t('einkauf.admin_empty'),
              key: const Key('vorlage-empty'),
              textAlign: TextAlign.center,
            )
          else
            for (final v in vorlagen)
              Card(
                key: Key('vorlage-row-${v.id}'),
                child: ListTile(
                  leading: IconButton(
                    key: Key('vorlage-qr-${v.id}'),
                    tooltip: context.t('einkauf.admin_qr'),
                    onPressed: () => _showQr(v),
                    icon: const FaIcon(FontAwesomeIcons.qrcode, size: 20),
                  ),
                  title: Text(v.artikel),
                  subtitle: _subtitle(context, v),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('vorlage-edit-${v.id}'),
                        tooltip: context.t('einkauf.admin_edit'),
                        onPressed: () => _edit(v),
                        icon: const FaIcon(FontAwesomeIcons.pen, size: 16),
                      ),
                      IconButton(
                        key: Key('vorlage-delete-${v.id}'),
                        tooltip: context.t('einkauf.admin_delete'),
                        onPressed: () => _delete(v),
                        icon: const FaIcon(FontAwesomeIcons.trash, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 20),
          TextButton(
            key: const Key('vorlage-admin-logout'),
            onPressed: () {
              context.read<LagerService>().adminLogout();
              _close();
            },
            child: Text(context.t('einkauf.admin_logout')),
          ),
        ],
      ),
    );
  }
}

/// QR-Code eines Schubladen-Codes zum Herunterladen (PNG mit Beschriftung)
/// und der Link zum Kopieren, z. B. für einen NFC-Kleber.
class _QrDialog extends StatefulWidget {
  const _QrDialog({required this.vorlage});
  final EinkaufVorlage vorlage;

  @override
  State<_QrDialog> createState() => _QrDialogState();
}

class _QrDialogState extends State<_QrDialog> {
  bool _saving = false;

  EinkaufVorlage get vorlage => widget.vorlage;

  String get _label => vorlage.menge.isEmpty
      ? vorlage.artikel
      : '${vorlage.artikel} (${vorlage.menge})';

  Future<void> _download() async {
    final saver = context.read<FileSaver>();
    final messenger = ScaffoldMessenger.of(context);
    final i18n = context.read<I18n>();
    setState(() => _saving = true);
    try {
      final bytes = await qrPng(VorlageService.link(vorlage.id), _label);
      final where = await saver.save(
        qrFileName(vorlage.artikel),
        bytes,
        'image/png',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(i18n.t('einkauf.admin_downloaded', {'file': where})),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(i18n.t('einkauf.admin_download_failed'))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = VorlageService.link(vorlage.id);
    final canSave = context.read<FileSaver>().supported;
    return AlertDialog(
      key: const Key('vorlage-qr-dialog'),
      title: Text(_label),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              // Feste Grösse: QrImageView misst sich per LayoutBuilder und
              // verträgt die Breitenberechnung des Dialogs sonst nicht.
              child: SizedBox.square(
                dimension: 220,
                child: QrImageView(
                  key: const Key('vorlage-qr-image'),
                  data: link,
                  size: 220,
                  backgroundColor: Colors.white,
                  semanticsLabel: context.t('einkauf.admin_qr'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              link,
              key: const Key('vorlage-link'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Text(
              context.t(
                canSave
                    ? 'einkauf.admin_qr_hint'
                    : 'einkauf.admin_download_unsupported',
              ),
              key: const Key('vorlage-qr-hint'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
            if (canSave) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('vorlage-download'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: _saving ? null : _download,
                icon: const FaIcon(FontAwesomeIcons.download, size: 16),
                label: Text(context.t('einkauf.admin_download')),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('vorlage-copy-link'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final copied = context.i18n.t('einkauf.admin_link_copied');
            await Clipboard.setData(ClipboardData(text: link));
            messenger.showSnackBar(SnackBar(content: Text(copied)));
          },
          child: Text(context.t('einkauf.admin_copy_link')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(context.t('common.close')),
        ),
      ],
    );
  }
}

class _VorlageFormDialog extends StatefulWidget {
  const _VorlageFormDialog({this.existing});
  final EinkaufVorlage? existing;

  @override
  State<_VorlageFormDialog> createState() => _VorlageFormDialogState();
}

class _VorlageFormDialogState extends State<_VorlageFormDialog> {
  late final _artikel = TextEditingController(text: widget.existing?.artikel);
  late final _menge = TextEditingController(text: widget.existing?.menge);
  late bool _ohneLogin = widget.existing?.ohneLogin ?? false;
  late bool _mengeFrei = widget.existing?.mengeFrei ?? false;
  bool _error = false;

  @override
  void dispose() {
    _artikel.dispose();
    _menge.dispose();
    super.dispose();
  }

  void _save() {
    final artikel = _artikel.text.trim();
    if (artikel.isEmpty) {
      setState(() => _error = true);
      return;
    }
    Navigator.of(context).pop(
      VorlageInput(
        artikel: artikel,
        menge: _menge.text.trim(),
        ohneLogin: _ohneLogin,
        mengeFrei: _mengeFrei,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('vorlage-form-dialog'),
      title: Text(
        context.t(
          widget.existing == null ? 'einkauf.admin_add' : 'einkauf.admin_edit',
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('vorlage-artikel'),
              controller: _artikel,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: context.t('einkauf.placeholder_item'),
                errorText: _error
                    ? context.t('einkauf.admin_error_item')
                    : null,
              ),
            ),
            TextField(
              key: const Key('vorlage-menge'),
              controller: _menge,
              maxLength: 40,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: context.t('einkauf.placeholder_amount'),
              ),
            ),
            SwitchListTile(
              key: const Key('vorlage-ohne-login'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('einkauf.admin_ohne_login')),
              subtitle: Text(context.t('einkauf.admin_ohne_login_hint')),
              value: _ohneLogin,
              onChanged: (v) => setState(() => _ohneLogin = v),
            ),
            SwitchListTile(
              key: const Key('vorlage-menge-frei'),
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('einkauf.admin_menge_frei')),
              subtitle: Text(context.t('einkauf.admin_menge_frei_hint')),
              value: _mengeFrei,
              onChanged: (v) => setState(() => _mengeFrei = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('common.cancel')),
        ),
        FilledButton(
          key: const Key('vorlage-save'),
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(context.t('common.save')),
        ),
      ],
    );
  }
}
