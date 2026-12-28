// QUÉ: conecta la hoja de opciones con las acciones reales del navegador.
// CÓMO: crea el despachador con la pestaña, WebView y estado visual activos.
// POR QUÉ: el coordinador de ventanas no debe construir menús ni diálogos (< 75 líneas).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/browser_external_app_behavior.dart';
import '../../application/browser_history_notifier.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_menu_action_handler.dart';
import 'browser_options_sheet.dart';

abstract final class BrowserOptionsLauncher {
  /// Ejecuta la selección desde la ruta del navegador, con el menú cerrado.
  static Future<void> show({
    required BuildContext context,
    required BuildContext anchor,
    required WidgetRef ref,
    required BrowserTabModel tab,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
    required ValueChanged<String> onNavigate,
    required ValueChanged<double> onZoomChanged,
    required VoidCallback onToggleDesktopMode,
    required VoidCallback onToggleDarkModeWeb,
    required VoidCallback onFindInPage,
  }) async {
    final shield = ref.read(browserPrivacyShieldProvider);
    final action = await BrowserOptionsSheet.show(
      anchor: anchor,
      tab: tab,
      isBookmarked: ref.read(browserHistoryProvider).isBookmarked(tab.url),
      isDesktopMode: isDesktopMode,
      isDarkModeWeb: isDarkModeWeb,
      isDataSaver: shield.dataSaverEnabled,
      isMusicMode: shield.audioOnlyMusicEnabled,
      isShieldActive: shield.isEffectiveForUrl(tab.url),
      externalAppModeLabel: ref.read(browserExternalAppBehaviorProvider).label,
    );
    if (!context.mounted || action == null) return;
    if (action == 'open_nano_account') {
      context.push('/account');
      return;
    }
    // Relee la pestaña y su controlador tras cerrar el menú para evitar datos obsoletos.
    final latestTab = ref
        .read(browserTabProvider)
        .tabs
        .where((item) => item.id == tab.id)
        .firstOrNull ?? tab;
    final latestController = ref
        .read(browserWebViewRegistryProvider)
        .controllerFor(latestTab.id);
    final handler = BrowserMenuActionHandler(
      context: context,
      ref: ref,
      tab: latestTab,
      controller: latestController,
      currentZoom: latestTab.zoomLevel,
      isDesktopMode: isDesktopMode,
      isDarkModeWeb: isDarkModeWeb,
      onNavigate: onNavigate,
      onZoomChanged: onZoomChanged,
      onToggleDesktopMode: onToggleDesktopMode,
      onToggleDarkModeWeb: onToggleDarkModeWeb,
      onFindInPage: onFindInPage,
    );
    await handler.handleAction(action);
  }
}
