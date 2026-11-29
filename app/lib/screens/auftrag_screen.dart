import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/error_reporter.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Auftrag für die Scharleitung erfassen. Geht an `/api/auftrag`
/// (backend/functions/auftrag.js), das einen To-do-Eintrag in WorkFlowY anlegt.
class AuftragScreen extends StatefulWidget {
  const AuftragScreen({super.key});

  @override
  State<AuftragScreen> createState() => _AuftragScreenState();
}

class _AuftragScreenState extends State<AuftragScreen> {
  // Grenzen wie in backend/functions/lib/workflowy.js.
  static const _maxTitle = 200;
  static const _maxDescription = 5000;
  static const _maxName = 100;

  final _name = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _timestamp = DateTime.now();
  late final _dateCtrl = TextEditingController(
    text: formatDateTime(_timestamp),
  );

  bool _busy = false;
  String _status = '';
  bool _statusIsError = false;
  bool _statusIsSuccess = false;
  Timer? _redirect;

  @override
  void dispose() {
    _redirect?.cancel();
    _dateCtrl.dispose();
    _name.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _setStatus(String message, {bool error = false, bool success = false}) {
    setState(() {
      _status = message;
      _statusIsError = error;
      _statusIsSuccess = success;
    });
  }

  String? _validate(I18n i18n) {
    if (_name.text.trim().isEmpty) return i18n.t('auftrag.error_no_name');
    if (_title.text.trim().isEmpty) return i18n.t('auftrag.error_no_title');
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final i18n = context.read<I18n>();
    final api = context.read<ApiClient>();
    final reporter = context.read<ErrorReporter>();
    final router = GoRouter.of(context);

    _setStatus('');
    final problem = _validate(i18n);
    if (problem != null) {
      _setStatus(problem, error: true);
      return;
    }

    setState(() => _busy = true);
    _setStatus(i18n.t('auftrag.sending'));

    int? statusCode;
    try {
      final response = await api.postJson('/api/auftrag', {
        'timestamp': _timestamp.toUtc().toIso8601String(),
        'melder_name': _name.text.trim(),
        'titel': _title.text.trim(),
        'beschreibung': _description.text.trim(),
      });
      statusCode = response.statusCode;
      if (statusCode < 200 || statusCode >= 300) {
        throw ApiException('Auftrag rejected', statusCode: statusCode);
      }
      _setStatus(i18n.t('auftrag.success'), success: true);
      _redirect = Timer(const Duration(milliseconds: 1200), () {
        router.go(Routes.success);
      });
    } on UnauthorizedException {
      router.go(Routes.login);
    } catch (e) {
      reporter.reportSubmissionFailure('auftrag', e, statusCode);
      if (!mounted) return;
      _setStatus(i18n.t('auftrag.error_send'), error: true);
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      busy: _busy,
      title: context.t('auftrag.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      action: HeaderAction(
        icon: FontAwesomeIcons.check,
        tooltip: context.t('common.save'),
        onPressed: _busy ? null : _submit,
      ),
      body: FormColumn(
        children: [
          FormGroup(
            label: context.t('auftrag.label_date'),
            child: JublaTextField(
              fieldKey: const Key('auftrag-date'),
              controller: _dateCtrl,
              readOnly: true,
            ),
          ),
          FormGroup(
            label: context.t('auftrag.label_reporter_name'),
            child: JublaTextField(
              fieldKey: const Key('auftrag-name'),
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(_maxName)],
              autofillHints: const [AutofillHints.name],
            ),
          ),
          FormGroup(
            label: context.t('auftrag.label_title'),
            child: JublaTextField(
              fieldKey: const Key('auftrag-title'),
              controller: _title,
              inputFormatters: [LengthLimitingTextInputFormatter(_maxTitle)],
              hint: context.t('auftrag.title_placeholder'),
            ),
          ),
          FormGroup(
            label: context.t('auftrag.label_description'),
            child: JublaTextField(
              fieldKey: const Key('auftrag-description'),
              controller: _description,
              inputFormatters: [LengthLimitingTextInputFormatter(_maxDescription)],
              hint: context.t('auftrag.description_placeholder'),
              minLines: 4,
              maxLines: 10,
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
