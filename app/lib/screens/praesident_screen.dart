import 'dart:async';

import 'package:material_ui/material_ui.dart';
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

/// Meldung an den Präsidenten. Netlify-Form `praesident` (url-encoded).
class PraesidentdentScreen extends StatefulWidget {
  const PraesidentdentScreen({super.key});

  @override
  State<PraesidentdentScreen> createState() => _PraesidentdentScreenState();
}

class _PraesidentdentScreenState extends State<PraesidentdentScreen> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  final _timestamp = DateTime.now();
  late final _dateCtrl = TextEditingController(
    text: formatDateTime(_timestamp),
  );
  bool _anonymous = false;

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
    if (!_anonymous && _name.text.trim().isEmpty) {
      return i18n.t('praesident.error_no_name');
    }
    if (_subject.text.trim().isEmpty) return i18n.t('praesident.error_no_subject');
    if (_message.text.trim().isEmpty) return i18n.t('praesident.error_no_message');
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
    _setStatus(i18n.t('praesident.sending'));

    int? statusCode;
    try {
      await forms.submitUrlEncoded({
        'form-name': 'praesident',
        'bot-field': '',
        'timestamp': _timestamp.toUtc().toIso8601String(),
        'anonym': _anonymous ? 'ja' : 'nein',
        'melder_name': _anonymous ? '' : _name.text.trim(),
        'betreff': _subject.text.trim(),
        'nachricht': _message.text.trim(),
      });
      router.go(Routes.success);
    } on UnauthorizedException {
      router.go(Routes.login);
    } catch (e) {
      if (e is ApiException) statusCode = e.statusCode;
      reporter.reportSubmissionFailure('praesident', e, statusCode);
      if (!mounted) return;
      _setStatus(i18n.t('praesident.error_send'), error: true);
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      busy: _busy,
      title: context.t('praesident.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      action: HeaderAction(
        icon: FontAwesomeIcons.check,
        tooltip: context.t('common.save'),
        onPressed: _busy ? null : _submit,
      ),
      body: FormColumn(
        children: [
          FormHint(
            context.t('praesident.hint'),
            key: const Key('praesident-hint'),
          ),
          FormGroup(
            label: context.t('praesident.label_date'),
            child: JublaTextField(
              fieldKey: const Key('praesident-date'),
              controller: _dateCtrl,
              readOnly: true,
            ),
          ),
          SwitchListTile(
            key: const Key('praesident-anonymous'),
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('praesident.label_anonymous')),
            subtitle: Text(context.t('praesident.anonymous_hint')),
            value: _anonymous,
            onChanged: _busy ? null : (v) => setState(() => _anonymous = v),
          ),
          if (!_anonymous)
            FormGroup(
              label: context.t('praesident.label_reporter_name'),
              child: JublaTextField(
                fieldKey: const Key('praesident-name'),
                controller: _name,
                autofillHints: const [AutofillHints.name],
              ),
            ),
          FormGroup(
            label: context.t('praesident.label_subject'),
            child: JublaTextField(
              fieldKey: const Key('praesident-subject'),
              controller: _subject,
              hint: context.t('praesident.subject_placeholder'),
            ),
          ),
          FormGroup(
            label: context.t('praesident.label_message'),
            child: JublaTextField(
              fieldKey: const Key('praesident-message'),
              controller: _message,
              hint: context.t('praesident.message_placeholder'),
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
