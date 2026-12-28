import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/chat_provider.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';
import '../../../features/automation/presentation/whatsapp_web/whatsapp_web_screen.dart';
import '../../../features/automation/presentation/widgets/nano_qa_report_sheet.dart';
import '../../../features/browser/application/browser_tab_notifier.dart';
import '../../../features/browser/application/browser_webview_registry.dart';
import '../../../features/browser/domain/browser_url_resolver.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import 'nano_nav_voice_dispatcher.dart';

part 'nano_search_intents.part.dart';

/// Despachador inteligente de comandos, búsquedas web y navegación de Nano AI.
///
/// QUÉ HACE: Analiza la intención del texto escrito en la barra de navegación o en Inicio
/// y ejecuta navegación real (rutas de la app, WebView, terminal o chat IA).
/// CÓMO FUNCIONA: Delega la clasificación de intenciones a `nano_search_intents.part.dart`
/// y sincroniza tanto el router como el controlador nativo del WebView activo.
/// POR QUÉ: Evita que URLs, búsquedas o rutas fallen como tareas o dejen el WebView sin cargar.
class NanoSearchDispatcher {
  const NanoSearchDispatcher._();

  /// Indica si [rawQuery] corresponde a navegación directa, URL, búsqueda web o consola.
  static bool isDirectNavigationOrSearch(String rawQuery) {
    final query = NanoNavVoiceDispatcher.normalizeSpoken(rawQuery);
    if (query.isEmpty) return false;
    final lower = query.toLowerCase();
    return NanoNavVoiceDispatcher.canHandleDirectly(query) ||
        _isBrowserHomeKeyword(lower) ||
        _isWebSearchOrUrl(query, lower) ||
        _isShellInvocation(query, lower) ||
        _directRoutes.containsKey(lower) ||
        _isSpecialModuleIntent(lower) ||
        lower == 'chat';
  }

  static bool _isSpecialModuleIntent(String lower) => const {
    'buho',
    'búho',
    'buho ai',
    'búho ai',
    'buho flotante',
    'qa',
    'pruebas qa',
    'pruebas de qa',
    'estudio qa',
  }.contains(lower);

  /// Enruta la consulta al navegador, terminal, pantalla destino o chat IA.
  static void dispatch(
    BuildContext context,
    String rawQuery, {
    WidgetRef? ref,
  }) {
    final query = NanoNavVoiceDispatcher.normalizeSpoken(rawQuery);
    if (query.isEmpty) return;
    final lower = query.toLowerCase();

    if (_isBrowserHomeKeyword(lower)) {
      AppRouter.router.go('/browser');
      return;
    }

    if (NanoNavVoiceDispatcher.tryDispatchCommand(context, query, ref: ref)) {
      return;
    }

    if (_isWebSearchOrUrl(query, lower)) {
      final cleanUrl = query.replaceFirst(_searchPrefixRegex, '').trim();
      final resolvedUrl = BrowserUrlResolver.resolveUrl(
        cleanUrl.isEmpty ? query : cleanUrl,
      );
      _openUrlInBrowser(context, resolvedUrl, ref: ref);
      return;
    }

    if (_isShellInvocation(query, lower)) {
      final cleanCmd = query.replaceFirst(RegExp(r'^[/ >\$]+'), '').trim();
      AppRouter.router.push(
        '/chat?terminal=1&cmd=${Uri.encodeComponent(cleanCmd.isEmpty ? query : cleanCmd)}',
      );
      return;
    }

    if (lower == 'buho' ||
        lower == 'búho' ||
        lower == 'buho ai' ||
        lower == 'búho ai' ||
        lower == 'buho flotante') {
      NanoFloatingWrapper.expand();
      return;
    }

    if (lower == 'qa' ||
        lower == 'pruebas qa' ||
        lower == 'pruebas de qa' ||
        lower == 'estudio qa') {
      NanoQaReportSheet.show(context);
      return;
    }

    final route = _directRoutes[lower];
    if (route != null) {
      if (route.$1 == '/whatsapp-web') {
        WhatsAppWebScreen.navigateTo(context);
        return;
      }
      route.$2
          ? AppRouter.router.go(route.$1)
          : NanoRoutePolicy.pushIfNotCurrent(AppRouter.router, route.$1);
      return;
    }

    if (lower == 'chat') {
      _openChatIfNeeded();
      return;
    }

    try {
      final container = ref == null
          ? ProviderScope.containerOf(context, listen: false)
          : null;
      if (ref != null) {
        ref.read(chatProvider.notifier).send(query);
      } else {
        container!.read(chatProvider.notifier).send(query);
      }
    } catch (_) {}
    _openChatIfNeeded();
  }

  /// Evita apilar una segunda instancia de `/chat` y opera incluso fuera de `GoRouterState`.
  static void _openChatIfNeeded() {
    NanoRoutePolicy.pushIfNotCurrent(AppRouter.router, '/chat');
  }

  static void _openUrlInBrowser(
    BuildContext context,
    String resolvedUrl, {
    WidgetRef? ref,
  }) {
    try {
      final container = ref == null
          ? ProviderScope.containerOf(context, listen: false)
          : null;
      final tabNotifier = ref != null
          ? ref.read(browserTabProvider.notifier)
          : container!.read(browserTabProvider.notifier);
      final activeTabId = ref != null
          ? ref.read(browserTabProvider).activeTabId
          : container!.read(browserTabProvider).activeTabId;
      final registry = ref != null
          ? ref.read(browserWebViewRegistryProvider)
          : container!.read(browserWebViewRegistryProvider);

      tabNotifier.updateActiveTab(url: resolvedUrl, isLoading: true);
      registry
          .controllerFor(activeTabId)
          ?.loadUrl(urlRequest: URLRequest(url: WebUri(resolvedUrl)));
    } catch (_) {}
    AppRouter.router.go('/browser?url=${Uri.encodeComponent(resolvedUrl)}');
  }
}
