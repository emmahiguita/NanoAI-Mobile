// QUÉ: Ejecuta las opciones reales del menú del navegador Nano Browser.
// CÓMO: Despacha acciones de navegación, escudos, ahorro de datos, PiP, compartir y caché.
// POR QUÉ: Centraliza la lógica de acciones de usuario sin violar el límite de 199 líneas.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../application/browser_external_app_behavior.dart';
import '../../application/browser_history_notifier.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_readability_extractor.dart';
import '../../application/browser_tab_notifier.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_scripts.dart';
import 'browser_credentials_sheet.dart';
import 'browser_data_mode_actions.dart';
import 'browser_dialog_helper.dart';
import 'browser_history_bookmarks_dialog.dart';
import 'browser_owl_assistant_sheet.dart';
import 'browser_privacy_shield_sheet.dart';
import 'browser_service_inspector_sheet.dart';
import 'browser_reader_mode_sheet.dart';
import 'browser_system_session_notice.dart';
import 'browser_zoom_sheet.dart';

part 'browser_menu_data_actions.part.dart';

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
    required this.context, required this.ref, required this.tab,
    required this.controller, required this.currentZoom,
    required this.isDesktopMode, required this.isDarkModeWeb,
    required this.onNavigate, required this.onZoomChanged,
    required this.onToggleDesktopMode, required this.onToggleDarkModeWeb,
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
        await BrowserPrivacyShieldSheet.show(context: context, tab: tab, controller: controller);
      case 'new_private_tab':
        ref.read(browserTabProvider.notifier).addPrivateTab();
        _showFeedback('🕵️ Pestaña privada abierta con perfil aislado');
      case 'new_agent_tab':
        ref.read(browserTabProvider.notifier).addAgentTab('sandbox');
        _showFeedback('🤖 Pestaña sandbox de agente abierta (perfil aislado)');
      case 'ask_owl_context':
        await BrowserOwlAssistantSheet.show(context, ref: ref, tab: tab, controller: controller);
      case 'show_history':
        BrowserHistoryBookmarksDialog.show(context: context, initialTabIndex: 1, onSelectUrl: onNavigate);
      case 'reader_mode':
        await _openReaderMode();
      case 'toggle_pip':
        final ok = await controller?.evaluateJavascript(
          source: "window.__nanoMediaBridge ? window.__nanoMediaBridge.command('pip') : false;",
        );
        if (ok != true) _showFeedback('Reproduce un video primero para activar PiP');
      case 'show_zoom_sheet':
        BrowserZoomSheet.show(context: context, tab: tab, currentZoom: currentZoom, controller: controller, onZoomChanged: onZoomChanged);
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
        onFindInPage();
      case 'share':
        await _sharePage();
      case 'copy_url':
        if (!_hasNavigableUrl) {
          _showFeedback('No hay enlace disponible para copiar');
          return;
        }
        await Clipboard.setData(ClipboardData(text: tab.url));
        _showFeedback('📋 Enlace copiado al portapapeles');
      case 'show_ssl':
        BrowserDialogHelper.showSslDialog(context, tab);
      case 'inspect_services':
        if (controller == null || !_hasNavigableUrl) return _showFeedback('Abre una página web');
        await BrowserServiceInspectorSheet.show(context: context, controller: controller, pageUrl: tab.url);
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

  bool get _hasNavigableUrl => tab.url.trim().isNotEmpty && !tab.url.trim().startsWith('about:');

  Future<void> _openReaderMode() async {
    final ctrl = controller;
    if (ctrl == null) return _showFeedback('Abre una página web para usar la vista de lectura');
    final article = await BrowserReadabilityExtractor.extractFromController(ctrl);
    if (!context.mounted) return;
    if (article == null || !article.hasContent) {
      return _showFeedback('No se detectó un artículo de lectura en esta página');
    }
    await BrowserReaderModeSheet.show(context: context, article: article);
  }

  void _toggleBookmark() {
    if (!_hasNavigableUrl) return _showFeedback('Abre una página web para guardarla en Favoritos');
    final wasBm = ref.read(browserHistoryProvider).isBookmarked(tab.url);
    ref.read(browserHistoryProvider.notifier).toggleBookmark(tab.url, tab.title);
    _showFeedback(!wasBm ? '⭐ Marcador guardado en Favoritos' : 'Marcador eliminado');
  }

  Future<void> _sharePage() async {
    if (!_hasNavigableUrl) return _showFeedback('No hay enlace disponible para compartir');
    try {
      await SharePlus.instance.share(ShareParams(text: tab.url, subject: tab.title));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: tab.url));
      _showFeedback('📋 Enlace copiado al portapapeles');
    }
  }

  void _openCredentials() {
    final uri = Uri.tryParse(tab.url);
    final domain = uri != null && uri.host.isNotEmpty ? uri.host : null;
    BrowserCredentialsSheet.show(
      context: context,
      currentDomain: domain,
      onAutofill: (u, p) => controller?.evaluateJavascript(source: BrowserScripts.buildAutofillScript(u, p)),
    );
  }

  Future<void> _openInSystemBrowser() async {
    final url = await controller?.getUrl();
    if (!context.mounted) return;
    final uri = url?.uriValue ?? Uri.tryParse(tab.url);
    if (uri == null) return _showFeedback('Esta página no tiene un enlace web para abrir.');
    await BrowserSystemSessionNotice.open(context, uri);
  }

  Future<void> _clearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Borrar caché del navegador'),
        content: const Text(
          '¿Deseas liberar la caché temporal del navegador sin cerrar tus sesiones vinculadas?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed == true) {
      // Solo limpia caché HTTP; evita removeSessionCookies() global que tumbaría WhatsApp Web.
      await InAppWebViewController.clearAllCache();
      if (!context.mounted) return;
      _showFeedback('🧹 Caché temporal liberada (sesiones conservadas)');
    }
  }
}
