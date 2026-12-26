import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../router.dart';
import '../services/auth_service.dart';
import '../services/platform_services.dart';
import '../theme.dart';
import '../widgets/lang_switcher.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _pin = TextEditingController();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
  );
  bool _busy = false;
  bool _error = false;
  String _errorKey = '';

  /// Seite aus dem Footer (Handbuch, Datenschutz), die nach dem Login geöffnet
  /// wird. Ohne Sitzung leitet der Server das Handbuch auf die Anmeldung um.
  _PendingPage? _pending;

  @override
  void dispose() {
    _pin.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _pin.text.isEmpty) return;
    final auth = context.read<AuthService>();
    // Router und Zielseite vor dem await lesen: danach kann der Router die
    // Login-Seite schon ersetzt haben und der GoRouterState fehlt im Kontext.
    final router = GoRouter.of(context);
    final opener = context.read<UrlOpener>();
    final pending = _pending;
    final target = Routes.returnTarget(
      GoRouterState.of(context).uri.queryParameters[Routes.fromParam],
    );
    setState(() {
      _busy = true;
      _error = false;
      _errorKey = '';
    });
    final result = await auth.login(_pin.text);
    if (result == LoginResult.success) {
      router.go(pending == null ? target : Routes.overview);
      if (pending != null) await opener.open(pending.url, sameTab: true);
      return;
    }
    if (!mounted) return;
    _pin.clear();
    setState(() {
      _busy = false;
      _error = true;
      _errorKey = switch (result) {
        LoginResult.invalidPin => 'login.error_invalid',
        LoginResult.rateLimited => 'login.error_rate_limited',
        _ => 'login.error_failed',
      };
    });
    _shake.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final i18n = context.watch<I18n>();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Material(
        color: Colors.white,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                    maxWidth: AppTheme.maxContentWidth,
                  ),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 20,
                      ),
                      child: Column(
                        children: [
                          const Spacer(),
                          const Text(
                            'JUBL(A)PP',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 25),
                          Text(
                            i18n.t('login.greeting'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 25),
                          Text(
                            i18n.t('login.group_name'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 50),
                          AnimatedBuilder(
                            animation: _shake,
                            builder: (context, child) {
                              final t = _shake.value;
                              final dx = t == 0 || t == 1
                                  ? 0.0
                                  : (t < 0.33
                                        ? -5.0
                                        : (t < 0.66 ? 5.0 : -5.0));
                              return Transform.translate(
                                offset: Offset(dx, 0),
                                child: child,
                              );
                            },
                            child: _LoginForm(
                              controller: _pin,
                              busy: _busy,
                              error: _error,
                              onSubmit: _submit,
                              placeholder: i18n.t('login.pin_placeholder'),
                              buttonLabel: i18n.t('login.submit'),
                            ),
                          ),
                          if (_error && _errorKey.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  i18n.t(_errorKey),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                            ),
                          const Spacer(),
                          _Footer(
                            pending: _pending,
                            onPick: (page) => setState(() => _pending = page),
                            onClear: () => setState(() => _pending = null),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.controller,
    required this.busy,
    required this.error,
    required this.onSubmit,
    required this.placeholder,
    required this.buttonLabel,
  });

  final TextEditingController controller;
  final bool busy;
  final bool error;
  final VoidCallback onSubmit;
  final String placeholder;
  final String buttonLabel;

  @override
  Widget build(BuildContext context) {
    final borderColor = error ? Colors.red : AppColors.primary;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: borderColor, width: 2),
    );
    return Column(
      children: [
        TextField(
          key: const Key('pin-field'),
          controller: controller,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => onSubmit(),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: 8,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: placeholder,
            hintStyle: const TextStyle(
              fontWeight: FontWeight.normal,
              color: Color(0xFF9E9E9E),
            ),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 15, right: 5),
              child: FaIcon(
                FontAwesomeIcons.key,
                size: 20,
                color: AppColors.primary,
              ),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 40),
            suffixIcon: const SizedBox(width: 40),
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            border: border,
            enabledBorder: border,
            focusedBorder: border,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('login-button'),
            onPressed: busy ? null : onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.primary.withValues(
                alpha: 0.8,
              ),
              disabledForegroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    buttonLabel.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Seite, die nach der Anmeldung geöffnet werden soll.
class _PendingPage {
  const _PendingPage(this.labelKey, this.url);
  final String labelKey;
  final Uri url;
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.pending,
    required this.onPick,
    required this.onClear,
  });

  final _PendingPage? pending;
  final ValueChanged<_PendingPage> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final i18n = context.watch<I18n>();
    return Column(
      children: [
        const LangSwitcher(dark: true),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          children: [
            _FooterLink(
              linkKey: const Key('login-link-handbook'),
              label: i18n.t('common.handbook'),
              onTap: () => onPick(
                _PendingPage('common.handbook', Uri.parse(AppConfig.handbookUrl)),
              ),
            ),
            _FooterLink(
              linkKey: const Key('login-link-privacy'),
              label: i18n.t('common.privacy'),
              onTap: () => onPick(
                _PendingPage('common.privacy', Uri.parse(AppConfig.privacyUrl)),
              ),
            ),
          ],
        ),
        if (pending != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    i18n.t('login.after_login_hint', {
                      'page': i18n.t(pending!.labelKey),
                    }),
                    key: const Key('login-pending-hint'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('login-pending-clear'),
                  tooltip: i18n.t('common.cancel'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          i18n.t('common.developed_by'),
          style: const TextStyle(fontSize: 13, color: AppColors.textDark),
        ),
        const SizedBox(height: 15),
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => context.read<UrlOpener>().open(
                  Uri.parse(AppConfig.changelogUrl),
                ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 30, vertical: 4),
              child: Text(
                'Version ${AppConfig.version}',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.linkKey,
    required this.label,
    required this.onTap,
  });

  final Key linkKey;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: linkKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textDark,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}
