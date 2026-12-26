import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/error_reporter.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';

/// Gruppenstunden-Rapport: Datum, Gruppe, Hauptleitung, weitere Leitende,
/// Anzahl Kinder, Dynamik (1–5), Programm und Bemerkungen. Geht an
/// `/api/rapport` (backend/functions/rapport.js), das ihn im Blatt
/// "Reporting" speichert (Teil des Monats-PDFs) und der Scharleitung mailt.
class RapportScreen extends StatefulWidget {
  const RapportScreen({super.key});

  @override
  State<RapportScreen> createState() => _RapportScreenState();
}

class _RapportScreenState extends State<RapportScreen> {
  final _date = TextEditingController(text: formatDate(DateTime.now()));
  final _group = TextEditingController();
  final _mainLeader = TextEditingController();
  final _leaders = TextEditingController();
  final _kids = TextEditingController();
  final _program = TextEditingController();
  final _notes = TextEditingController();

  final Map<String, String?> _errors = {};
  int? _dynamics;
  bool _busy = false;
  String _status = '';
  bool _statusIsError = false;
  bool _statusIsSuccess = false;
  Timer? _redirect;

  @override
  void dispose() {
    _redirect?.cancel();
    for (final c in [
      _date,
      _group,
      _mainLeader,
      _leaders,
      _kids,
      _program,
      _notes,
    ]) {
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
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked != null) _date.text = formatDate(picked);
  }

  bool _validate(I18n i18n) {
    final errors = <String, String?>{
      'group': _group.text.trim().isEmpty
          ? i18n.t('rapport.error_group')
          : null,
      'mainLeader': _mainLeader.text.trim().isEmpty
          ? i18n.t('rapport.error_main_leader')
          : null,
      'kids': int.tryParse(_kids.text) == null
          ? i18n.t('rapport.error_kids')
          : null,
      'dynamics': _dynamics == null ? i18n.t('rapport.error_dynamics') : null,
      'program': _program.text.trim().isEmpty
          ? i18n.t('rapport.error_program')
          : null,
    };
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    final valid = errors.values.every((e) => e == null);
    if (!valid) _setStatus(i18n.t('rapport.error_check_fields'), error: true);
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
    _setStatus(i18n.t('rapport.saving'));

    int? statusCode;
    try {
      final response = await api.postJson('/api/rapport', {
        'datum': _date.text.trim(),
        'gruppe': _group.text.trim(),
        'hauptleitung': _mainLeader.text.trim(),
        'leitende': _leaders.text.trim(),
        'anzahlKinder': int.parse(_kids.text),
        'dynamik': _dynamics,
        'programm': _program.text.trim(),
        'bemerkungen': _notes.text.trim(),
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
          code ?? i18n.t('rapport.error_unknown'),
          statusCode: statusCode,
        );
      }
      _setStatus(i18n.t('rapport.success'), success: true);
      _redirect = Timer(const Duration(milliseconds: 1200), () {
        router.go(Routes.success);
      });
    } on UnauthorizedException {
      router.go(Routes.login);
    } catch (e) {
      reporter.reportSubmissionFailure('rapport', e, statusCode);
      if (!mounted) return;
      _setStatus(
        i18n.t('rapport.error_save', {'message': e.toString()}),
        error: true,
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: context.t('rapport.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.groupHour),
      action: HeaderAction(
        icon: FontAwesomeIcons.check,
        tooltip: context.t('common.save'),
        onPressed: _busy ? null : _submit,
      ),
      body: FormColumn(
        children: [
          FormHint(context.t('rapport.hint'), key: const Key('rapport-hint')),
          FormGroup(
            label: context.t('rapport.label_date'),
            child: JublaTextField(
              fieldKey: const Key('rapport-date'),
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
            label: context.t('rapport.label_group'),
            child: JublaTextField(
              fieldKey: const Key('rapport-group'),
              controller: _group,
              hint: context.t('rapport.placeholder_group'),
              errorText: _errors['group'],
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_main_leader'),
            child: JublaTextField(
              fieldKey: const Key('rapport-main-leader'),
              controller: _mainLeader,
              hint: context.t('strike.label_name_placeholder'),
              errorText: _errors['mainLeader'],
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_leaders'),
            child: JublaTextField(
              fieldKey: const Key('rapport-leaders'),
              controller: _leaders,
              hint: context.t('rapport.placeholder_leaders'),
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_kids'),
            child: JublaTextField(
              fieldKey: const Key('rapport-kids'),
              controller: _kids,
              keyboardType: TextInputType.number,
              hint: '0',
              errorText: _errors['kids'],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_dynamics'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JublaDropdown<int>(
                  fieldKey: const Key('rapport-dynamics'),
                  value: _dynamics,
                  placeholder: context.t('common.please_select'),
                  items: [
                    for (var i = 1; i <= 5; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(context.t('rapport.dynamics_$i')),
                      ),
                  ],
                  onChanged: (v) => setState(() => _dynamics = v),
                ),
                if (_errors['dynamics'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 12),
                    child: Text(
                      _errors['dynamics']!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_program'),
            child: JublaTextField(
              fieldKey: const Key('rapport-program'),
              controller: _program,
              minLines: 3,
              maxLines: 8,
              hint: context.t('rapport.placeholder_program'),
              errorText: _errors['program'],
            ),
          ),
          FormGroup(
            label: context.t('rapport.label_notes'),
            child: JublaTextField(
              fieldKey: const Key('rapport-notes'),
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              hint: context.t('rapport.placeholder_notes'),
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
