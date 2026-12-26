import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../theme.dart';
import '../widgets/page_scaffold.dart';

/// Zeigt eine Webseite innerhalb der App (nur Android/iOS).
///
/// Zurück geht zuerst im Verlauf der Seite, danach schliesst die Seite.
/// Links mit anderen Schemata (tel, mailto …) und Download-Seiten öffnen
/// extern.
class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.uri});

  final Uri uri;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  // Eigener Notifier: Nur der Balken zeichnet bei Fortschritt neu, nicht die
  // ganze Seite samt WebView.
  final ValueNotifier<int> _progress = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) => _progress.value = value,
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null ||
                ((uri.isScheme('http') || uri.isScheme('https')) &&
                    !AppConfig.opensInBrowser(uri))) {
              return NavigationDecision.navigate;
            }
            launchUrl(uri, mode: LaunchMode.externalApplication).ignore();
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(widget.uri);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _onBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: PageScaffold(
        title: widget.uri.host,
        leadingTooltip: context.t('common.close'),
        onLeading: () => Navigator.of(context).pop(),
        showLangSwitcher: false,
        fillBody: true,
        body: Column(
          children: [
            ValueListenableBuilder<int>(
              valueListenable: _progress,
              builder: (_, value, _) => value < 100
                  ? LinearProgressIndicator(
                      value: value / 100,
                      color: AppColors.primary,
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(child: WebViewWidget(controller: _controller)),
          ],
        ),
      ),
    );
  }
}
