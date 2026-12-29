// browser_menu_action_handler.dart — Despachador de acciones reales del menú de Nano Browser.
// QUÉ HACE: Ejecuta las opciones seleccionadas por el usuario: navegación, escudos, DevTools
//   acoplado en vivo, Centro de plugins (PC7), modo lectura, PiP, credenciales y caché.
// CÓMO FUNCIONA: Enruta cada acción declarativa de `BrowserOptionsCatalog` hacia su proveedor
//   o controlador nativo delegando datos, DevTools y caché a `browser_menu_data_actions.part.dart`.
// POR QUÉ EXISTE: Centraliza acciones de usuario cumpliendo SOLID y < 199 líneas.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_external_app_behavior.dart';
import '../../application/browser_history_notifier.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_readability_extractor.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/nano_plugin_manager.dart';
import '../../domain/browser_tab_model.dart';
import '../../domain/browser_url_sanitizer.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_credentials_sheet.dart';
import 'browser_data_mode_actions.dart';
import 'browser_dialog_helper.dart';
import 'browser_downloads_sheet.dart';
import 'browser_history_bookmarks_dialog.dart';
import 'browser_media_capture_sheet.dart';
import 'browser_owl_assistant_sheet.dart';
import 'browser_privacy_shield_sheet.dart';
import 'browser_reader_mode_sheet.dart';
import 'browser_system_session_notice.dart';
import 'browser_zoom_sheet.dart';
import 'nano_plugin_center_sheet.dart';

part 'browser_menu_data_actions.part.dart';
part 'browser_menu_media_actions.part.dart';

class BrowserMenuActionHandler {
  final BuildContext context;
  final WidgetRef ref;
  final BrowserTabModel tab;
  final InAppWebViewController? controller;
  final double currentZoom;
  final bool isDesktopMode, isDarkModeWeb;
  final ValueChanged<String> onNavigate;
  final ValueChanged<double> onZoomChanged;
  final VoidCallback onToggleDesktopMode, onToggleDarkModeWeb, onFindInPage;

  BrowserMenuActionHandler({
    required this.context,
    required this.ref,
    required this.tab,
    required this.controller,
    required this.currentZoom,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.onNavigate,
    required this.onZoomChanged,
    required this.onToggleDesktopMode,
    required this.onToggleDarkModeWeb,
    required this.onFindInPage,
  });

  void _showFeedback(String msg) => BrowserDialogHelper.showFeedback(context, msg);

  Future<void> handleAction(String action) async {
    if (!context.mounted) return;
    try {
      await _executeAction(action);
    } catch (_) {
      _showFeedback('No se pudo completar la acción.');
    }
  }

  /// Enruta cada acción del catálogo del menú hacia su caso de uso real.
  Future<void> _executeAction(String action) async {
    switch (action) {
      case 'show_privacy_shield':
        await BrowserPrivacyShieldSheet.show(
          context: context,
          tab: tab,
          controller: controller,
        );
      case 'new_private_tab':
        ref.read(browserTabProvider.notifier).addPrivateTab();
        _showFeedback('🕵️ Pestaña privada abierta con perfil aislado');
      case 'new_agent_tab':
        ref.read(browserTabProvider.notifier).addAgentTab('sandbox');
        _showFeedback('🤖 Pestaña sandbox de agente abierta (perfil aislado)');
      case 'ask_owl_context':
        await BrowserOwlAssistantSheet.show(
          context,
          ref: ref,
          tab: tab,
          controller: controller,
        );
      case 'show_downloads':
        await BrowserDownloadsSheet.show(context);
      case 'capture_page_media':
        await _capturePageMedia();
      case 'show_history':
        BrowserHistoryBookmarksDialog.show(
          context: context,
          initialTabIndex: 1,
          onSelectUrl: onNavigate,
        );
      case 'reader_mode':
        await _openReaderMode();
      case 'toggle_music_mode':
        await _toggleMusicMode();
      case 'show_zoom_sheet':
        BrowserZoomSheet.show(
          context: context,
          tab: tab,
          currentZoom: currentZoom,
          controller: controller,
          onZoomChanged: onZoomChanged,
          onGridViewChanged: (grid) => ref
              .read(browserTabProvider.notifier)
              .updateTabById(tab.id, isGridView: grid),
        );
      case 'toggle_desktop_mode':
        onToggleDesktopMode();
        _showFeedback(isDesktopMode ? 'Modo móvil activado' : 'Modo escritorio activado');
      case 'toggle_dark_web':
        onToggleDarkModeWeb();
        _showFeedback(isDarkModeWeb ? 'Modo oscuro desactivado' : 'Modo oscuro web activado');
      case 'toggle_data_saver':
        await _toggleDataSaver();
      case 'toggle_bookmark':
        _toggleBookmark();
      case 'find_in_page':
        if (!_hasNavigableUrl) {
          return _showFeedback('Abre una página web para buscar en ella');
        }
        onFindInPage();
      case 'share':
        await _sharePage();
      case 'print_pdf':
        await _printPdf();
      case 'reopen_closed_tab':
        final reopened = ref.read(browserTabProvider.notifier).reopenLastClosedTab();
        _showFeedback(
          reopened != null ? '↩️ Pestaña restaurada' : 'No hay pestañas cerradas recientes',
        );
      case 'copy_url':
        await _copyCleanUrl();
      case 'show_ssl':
        BrowserDialogHelper.showSslDialog(context, tab, controller: controller);
      case 'inspect_services':
        await _openDevToolsInspector();
      case 'open_plugin_center':
        await NanoPluginCenterSheet.show(context);
      case 'show_credentials':
        _openCredentials();
      case 'open_system_browser':
        await _openInSystemBrowser();
      case 'open_youtube':
        await BrowserSystemSessionNotice.openYouTube(context, Uri.tryParse(tab.url));
      case 'cycle_external_app_mode':
        await ref.read(browserExternalAppBehaviorProvider.notifier).cycle();
        _showFeedback('Enlaces a apps: ${ref.read(browserExternalAppBehaviorProvider).label}');
      case 'clear_cache':
        await _clearCache();
    }
  }

  bool get _hasNavigableUrl =>
      tab.url.trim().isNotEmpty && !tab.url.trim().startsWith('about:');
}
