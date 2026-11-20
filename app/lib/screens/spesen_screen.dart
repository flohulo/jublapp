import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/error_reporter.dart';
import '../services/platform_services.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Spesen einreichen: Datum, Name, Betrag, Zweck, IBAN und 1–[maxBelege]
/// Fotos der Belege. Geht an `/api/spesen` (backend/functions/spesen.js), das
/// die Belege per Mail an die Kasse schickt und eine Zeile im Blatt "Spesen"
/// anlegt.
class SpesenScreen extends StatefulWidget {
  const SpesenScreen({super.key});

  /// Gleiche Grenze wie MAX_BELEGE in backend/functions/lib/spesen.js.
  static const int maxBelege = 3;

  @override
  State<SpesenScreen> createState() => _SpesenScreenState();
}

/// Prüft eine IBAN (Länge, Zeichen, Prüfziffer mod 97) wie
/// `normalizeIban` in backend/functions/lib/spesen.js.
bool isValidIban(String input) {
  final iban = input.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]{10,30}$').hasMatch(iban)) return false;
  final moved = iban.substring(4) + iban.substring(0, 4);
  var rest = 0;
  for (final unit in moved.codeUnits) {
    final digits = unit >= 65
        ? (unit - 55).toString()
        : String.fromCharCode(unit);
    for (final d in digits.codeUnits) {
      rest = (rest * 10 + (d - 48)) % 97;
    }
  }
  return rest == 1;
}

class _SpesenScreenState extends State<SpesenScreen> {
  final _date = TextEditingController(text: formatDate(DateTime.now()));
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _purpose = TextEditingController();
  final _iban = TextEditingController();
  final List<PickedPhoto> _belege = [];

  final Map<String, String?> _errors = {};
  bool _busy = false;
  String _status = '';
  bool _statusIsError = false;
  bool _statusIsSuccess = false;
  Timer? _redirect;

  @override
  void dispose() {
    _redirect?.cancel();
    for (final c in [_date, _name, _amount, _purpose, _iban]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setStatus(String message, {bool error = false, bool success = false}) {
    setState(() {
      _status = message;
      _statusIsError = error;
      _statusIsSuccess = success;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) _date.text = formatDate(picked);
  }

  void _addBelege(List<PickedPhoto> picked) {
    if (picked.isEmpty) return;
    final i18n = context.read<I18n>();
    final room = SpesenScreen.maxBelege - _belege.length;
    setState(() {
      _belege.addAll(picked.take(room < 0 ? 0 : room));
      _errors['belege'] = null;
    });
    if (picked.length > room) {
      _setStatus(
        i18n.t('spesen.error_too_many', {'max': SpesenScreen.maxBelege}),
        error: true,
      );
    }
  }

  Future<void> _pick({required bool camera}) async {
    final picker = context.read<PhotoPicker>();
    final i18n = context.read<I18n>();
    final reporter = context.read<ErrorReporter>();
    try {
      if (camera) {
        final photo = await picker.takePhoto();
        if (photo != null) _addBelege([photo]);
      } else {
        _addBelege(await picker.pickFromGallery());
      }
    } catch (e) {
      reporter.reportSubmissionFailure('spesen', e);
      if (mounted) _setStatus(i18n.t('spesen.error_image'), error: true);
    }
  }

  static final _amountPattern = RegExp(r'^\d{1,5}([.,]\d{1,2})?$');

  bool _validate(I18n i18n) {
    final amount = _amount.text.trim();
    final parsed = double.tryParse(amount.replaceAll(',', '.'));
    final amountOk =
        _amountPattern.hasMatch(amount) &&
        parsed != null &&
        parsed > 0 &&
        parsed <= 10000;
    final errors = <String, String?>{
      'name': _name.text.trim().isEmpty ? i18n.t('spesen.error_name') : null,
      'amount': amountOk ? null : i18n.t('spesen.error_amount'),
      'purpose': _purpose.text.trim().isEmpty
          ? i18n.t('spesen.error_purpose')
          : null,
      'iban': isValidIban(_iban.text) ? null : i18n.t('spesen.error_iban'),
      'belege': _belege.isEmpty ? i18n.t('spesen.error_receipt') : null,
    };
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    final valid = errors.values.every((e) => e == null);
    if (!valid) _setStatus(i18n.t('spesen.error_check_fields'), error: true);
    return valid;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final i18n = context.read<I18n>();
    final api = context.read<ApiClient>();
    final reporter = context.read<ErrorReporter>();
    final router = GoRouter.of(context);

    if (!_validate(i18n)) return;

    setState(() => _busy = true);
    _setStatus(i18n.t('spesen.saving'));

    int? statusCode;
    try {
      final response = await api.postJson('/api/spesen', {
        'datum': _date.text.trim(),
        'name': _name.text.trim(),
        'betrag': _amount.text.trim(),
        'zweck': _purpose.text.trim(),
        'iban': _iban.text.trim(),
        'belege': [
          for (final b in _belege)
            {'type': b.mimeType, 'data': base64Encode(b.bytes)},
        ],
        'version': AppConfig.version,
      });
      statusCode = response.statusCode;
      if (statusCode < 200 || statusCode >= 300) {
        String? code;
        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map && data['error'] is String) code = data['error'];
        } catch (_) {}
        throw ApiException(
          code ?? i18n.t('spesen.error_unknown'),
          statusCode: statusCode,
        );
      }
      _setStatus(i18n.t('spesen.success'), success: true);
      _redirect = Timer(const Duration(milliseconds: 1200), () {
        router.go(Routes.success);
      });
    } on UnauthorizedException {
      router.go(Routes.login);
    } catch (e) {
      reporter.reportSubmissionFailure('spesen', e, statusCode);
      if (!mounted) return;
      _setStatus(
        i18n.t('spesen.error_save', {'message': e.toString()}),
        error: true,
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picker = context.read<PhotoPicker>();
    return PageScaffold(
      title: context.t('spesen.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.overview),
      action: HeaderAction(
        icon: FontAwesomeIcons.check,
        tooltip: context.t('common.save'),
        onPressed: _busy ? null : _submit,
      ),
      body: FormColumn(
        children: [
          Text(
            context.t('spesen.intro'),
            style: const TextStyle(color: AppColors.muted),
          ),
          FormGroup(
            label: context.t('spesen.label_date'),
            child: JublaTextField(
              fieldKey: const Key('spesen-date'),
              controller: _date,
              readOnly: true,
              onTap: _pickDate,
              suffixIcon: IconButton(
                icon: const FaIcon(FontAwesomeIcons.calendarDays, size: 18),
                onPressed: _pickDate,
              ),
            ),
          ),
          FormGroup(
            label: context.t('spesen.label_name'),
            child: JublaTextField(
              fieldKey: const Key('spesen-name'),
              controller: _name,
              autofillHints: const [AutofillHints.name],
              errorText: _errors['name'],
            ),
          ),
          FormGroup(
            label: context.t('spesen.label_amount'),
            child: JublaTextField(
              fieldKey: const Key('spesen-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              hint: '0.00',
              errorText: _errors['amount'],
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(8),
              ],
            ),
          ),
          FormGroup(
            label: context.t('spesen.label_purpose'),
            child: JublaTextField(
              fieldKey: const Key('spesen-purpose'),
              controller: _purpose,
              minLines: 2,
              maxLines: 5,
              hint: context.t('spesen.placeholder_purpose'),
              errorText: _errors['purpose'],
            ),
          ),
          FormGroup(
            label: context.t('spesen.label_iban'),
            child: JublaTextField(
              fieldKey: const Key('spesen-iban'),
              controller: _iban,
              hint: 'CH00 0000 0000 0000 0000 0',
              errorText: _errors['iban'],
              inputFormatters: [LengthLimitingTextInputFormatter(42)],
            ),
          ),
          FormGroup(
            label: context.t('spesen.label_receipts', {
              'max': SpesenScreen.maxBelege,
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      key: const Key('spesen-gallery'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      onPressed:
                          _busy || _belege.length >= SpesenScreen.maxBelege
                          ? null
                          : () => _pick(camera: false),
                      icon: const FaIcon(FontAwesomeIcons.images, size: 16),
                      label: Text(context.t('spesen.receipt_gallery')),
                    ),
                    if (picker.cameraSupported)
                      FilledButton.icon(
                        key: const Key('spesen-camera'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        onPressed:
                            _busy || _belege.length >= SpesenScreen.maxBelege
                            ? null
                            : () => _pick(camera: true),
                        icon: const FaIcon(FontAwesomeIcons.camera, size: 16),
                        label: Text(context.t('spesen.receipt_camera')),
                      ),
                  ],
                ),
                if (_errors['belege'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _errors['belege']!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (_belege.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var i = 0; i < _belege.length; i++)
                          _BelegPreview(
                            key: Key('spesen-beleg-$i'),
                            photo: _belege[i],
                            removeLabel: context.t('common.remove'),
                            onRemove: _busy
                                ? null
                                : () => setState(() => _belege.removeAt(i)),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          StatusMessage(
            _status,
            isError: _statusIsError,
            isSuccess: _statusIsSuccess,
          ),
        ],
      ),
    );
  }
}

class _BelegPreview extends StatelessWidget {
  const _BelegPreview({
    super.key,
    required this.photo,
    required this.removeLabel,
    required this.onRemove,
  });

  final PickedPhoto photo;
  final String removeLabel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 90,
      height: 90,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              photo.bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: Colors.black12,
                child: Icon(Icons.receipt_long),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              tooltip: removeLabel,
              onPressed: onRemove,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(backgroundColor: Colors.black54),
              icon: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
