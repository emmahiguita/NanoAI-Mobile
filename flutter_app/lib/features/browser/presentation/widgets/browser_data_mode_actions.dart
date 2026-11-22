import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';

/// Propaga preferencias de datos conservando el perfil de cada pestaña.
abstract final class BrowserDataModeActions {
  /// Recarga la vista que inició el cambio si todavía conserva su controlador.
  static Future<void> syncAndReload({
    required BuildContext context,
    required WidgetRef ref,
    required String tabId,
    required InAppWebViewController? controller,
  }) async {
    if (!context.mounted) return;
    final registry = ref.read(browserWebViewRegistryProvider);
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    final tabs = ref.read(browserTabProvider).tabs;
    await Future.wait(
      tabs.map((tab) => shield.syncController(
        registry.controllerFor(tab.id), tab.url, profileId: tab.profileId,
      )),
    );
    if (context.mounted && identical(registry.controllerFor(tabId), controller)) {
      await controller?.reload();
    }
  }
}
