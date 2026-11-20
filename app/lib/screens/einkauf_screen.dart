import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/einkauf_service.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Gemeinsame Einkaufsliste: Artikel hinzufügen, abhaken, löschen und
/// erledigte Artikel gesammelt entfernen.
class EinkaufScreen extends StatefulWidget {
  const EinkaufScreen({super.key});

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

  @override
  void initState() {
    super.initState();
    _load();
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
    final hasDone = _items?.any((i) => i.erledigt) ?? false;
    return PageScaffold(
      title: context.t('einkauf.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      action: HeaderAction(
        key: const Key('einkauf-clear-done'),
        icon: FontAwesomeIcons.broom,
        tooltip: context.t('einkauf.clear_done'),
        onPressed: hasDone && !_busy
            ? () => _change((s) => s.removeDone())
            : null,
      ),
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
