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
import '../../application/browser_pip_notifier.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_readability_extractor.dart';
import '../../application/browser_tab_notifier.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_scripts.dart';
import 'browser_credentials_sheet.dart';
import 'browser_dialog_helper.dart';
import 'browser_history_bookmarks_dialog.dart';
import 'browser_owl_assistant_sheet.dart';
import 'browser_privacy_shield_sheet.dart';
import 'browser_reader_mode_sheet.dart';
import 'browser_system_session_notice.dart';
import 'browser_zoom_sheet.dart';

class BrowserMenuActionHandler {
  final BuildContext context;
  final WidgetRef ref;
  final BrowserTabModel tab;
  final InAppWebViewController? controller;
  final double currentZoom;
  final bool isDesktopMode, isDarkModeWeb;
  final ValueChanged<String> onNavigate;
  final VoidCallback onToggleCarousel;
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
    required this.onToggleCarousel,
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

  Future<void> _executeAction(String action) async {
    switch (action) {
      case 'toggle_carousel':
        onToggleCarousel();
      case 'show_privacy_shield':
        await BrowserPrivacyShieldSheet.show(context: context, tab: tab, controller: controller);
      case 'ask_owl_context':
        await BrowserOwlAssistantSheet.show(context, ref: ref, tab: tab, controller: controller);
      case 'show_bookmarks':
        BrowserHistoryBookmarksDialog.show(context: context, initialTabIndex: 0, onSelectUrl: onNavigate);
      case 'show_history':
        BrowserHistoryBookmarksDialog.show(context: context, initialTabIndex: 1, onSelectUrl: onNavigate);
      case 'new_tab':
        ref.read(browserTabProvider.notifier).addTab();
        _showFeedback('Nueva pestaña abierta');
      case 'reader_mode':
        await _openReaderMode();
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
      case 'pip_mode':
        await _activatePip();
      case 'share':
        await _sharePage();
      case 'copy_url':
        await Clipboard.setData(ClipboardData(text: tab.url));
        _showFeedback('📋 Enlace copiado al portapapeles');
      case 'show_ssl':
        BrowserDialogHelper.showSslDialog(context, tab);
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

  Future<void> _openReaderMode() async {
    final ctrl = controller;
    if (ctrl == null) return;
    final article = await BrowserReadabilityExtractor.extractFromController(ctrl);
    if (!context.mounted) return;
    if (article == null || !article.hasContent) {
      return _showFeedback('No se detectó un artículo de lectura en esta página');
    }
    await BrowserReaderModeSheet.show(context: context, article: article);
  }

  Future<void> _toggleDataSaver() async {
    final cur = ref.read(browserPrivacyShieldProvider).dataSaverEnabled;
    final next = !cur;
    await ref.read(browserPrivacyShieldProvider.notifier).setDataSaverEnabled(next);
    await ref.read(browserPrivacyShieldProvider.notifier).syncController(controller, tab.url);
    _showFeedback(next ? '⚡ Ahorro activado: YouTube a 144p y caché agresiva' : 'Modo Ahorro de Datos desactivado');
  }

  void _toggleBookmark() {
    final wasBm = ref.read(browserHistoryProvider).isBookmarked(tab.url);
    ref.read(browserHistoryProvider.notifier).toggleBookmark(tab.url, tab.title);
    _showFeedback(!wasBm ? '⭐ Marcador guardado en Favoritos' : 'Marcador eliminado');
  }

  Future<void> _activatePip() async {
    final ok = await ref.read(browserPipProvider.notifier).activatePip(
      tabId: tab.id, url: tab.url, title: tab.title, controller: controller,
    );
    if (!ok && context.mounted) _showFeedback('No se detectó video HTML5 en reproducción');
  }

  Future<void> _sharePage() async {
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
        title: const Text('Borrar datos de navegación'),
        content: const Text('¿Deseas liberar la memoria caché y cookies temporales del navegador?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed == true) {
      await InAppWebViewController.clearAllCache();
      _showFeedback('🧹 Caché y datos temporales liberados');
    }
  }
}
