import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../i18n/i18n.dart';
import '../services/app_reload.dart';
import '../services/platform_services.dart';
import '../services/update_service.dart';
import '../theme.dart';

/// Legt das Update-Banner unten über die ganze App (als `builder` der
/// `MaterialApp`), solange eine neuere Version verfügbar ist.
class UpdateBannerHost extends StatelessWidget {
  const UpdateBannerHost({super.key, required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final update = context.watch<UpdateService>();
    final available = update.available;
    return Stack(
      children: [
        Positioned.fill(child: child ?? const SizedBox.shrink()),
        if (available != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _UpdateBanner(
                    update: available,
                    reloadsInPlace: update.reloadsInPlace,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.update, required this.reloadsInPlace});

  final AppUpdate update;
  final bool reloadsInPlace;

  Future<void> _apply(BuildContext context) async {
    if (reloadsInPlace) {
      await reloadApp();
    } else {
      await context.read<UrlOpener>().open(Uri.parse(AppConfig.latestReleaseUrl));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('update-banner'),
      color: Colors.white,
      elevation: 6,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t('update.available', {'version': update.version}),
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                children: [
                  TextButton(
                    key: const Key('update-later'),
                    onPressed: context.read<UpdateService>().dismiss,
                    child: Text(context.t('update.later')),
                  ),
                  TextButton(
                    key: const Key('update-apply'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                    onPressed: () => _apply(context),
                    child: Text(
                      context.t(
                        reloadsInPlace ? 'update.reload' : 'update.download',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
