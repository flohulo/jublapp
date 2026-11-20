import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/error_reporter.dart';
import '../services/forms_service.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Meldung an den Präsi. Netlify-Form `praesi` (url-encoded).
class PraesiScreen extends StatefulWidget {
  const PraesiScreen({super.key});

  @override
  State<PraesiScreen> createState() => _PraesiScreenState();
}

class _PraesiScreenState extends State<PraesiScreen> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _message = TextEditingController();

  bool _busy = false;
  String _status = '';
  bool _statusIsError = false;
  bool _statusIsSuccess = false;
  Timer? _redirect;

  @override
  void dispose() {
    _redirect?.cancel();
    _name.dispose();
    _subject.dispose();
    _message.dispose();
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
    if (_name.text.trim().isEmpty) return i18n.t('praesi.error_no_name');
    if (_subject.text.trim().isEmpty) return i18n.t('praesi.error_no_subject');
    if (_message.text.trim().isEmpty) return i18n.t('praesi.error_no_message');
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final i18n = context.read<I18n>();
    final forms = context.read<FormsService>();
    final reporter = context.read<ErrorReporter>();
    final router = GoRouter.of(context);

    _setStatus('');
    final problem = _validate(i18n);
    if (problem != null) {
      _setStatus(problem, error: true);
      return;
    }

    setState(() => _busy = true);
    _setStatus(i18n.t('praesi.sending'));

    int? statusCode;
    try {
      await forms.submitUrlEncoded({
        'form-name': 'praesi',
        'bot-field': '',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'melder_name': _name.text.trim(),
        'betreff': _subject.text.trim(),
        'nachricht': _message.text.trim(),
      });
      router.go(Routes.success);
    } on UnauthorizedException {
      router.go(Routes.login);
    } catch (e) {
      if (e is ApiException) statusCode = e.statusCode;
      reporter.reportSubmissionFailure('praesi', e, statusCode);
      if (!mounted) return;
      _setStatus(i18n.t('praesi.error_send'), error: true);
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('praesi.title'),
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
            label: context.t('praesi.label_reporter_name'),
            child: JublaTextField(
              fieldKey: const Key('praesi-name'),
              controller: _name,
              autofillHints: const [AutofillHints.name],
            ),
          ),
          FormGroup(
            label: context.t('praesi.label_subject'),
            child: JublaTextField(
              fieldKey: const Key('praesi-subject'),
              controller: _subject,
              hint: context.t('praesi.subject_placeholder'),
            ),
          ),
          FormGroup(
            label: context.t('praesi.label_message'),
            child: JublaTextField(
              fieldKey: const Key('praesi-message'),
              controller: _message,
              hint: context.t('praesi.message_placeholder'),
              minLines: 5,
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
