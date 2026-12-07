// web_tool_handler.dart — Manejador de navegación URL, consulta HTTP y búsqueda estructurada.
// QUÉ HACE: Ejecuta `openUrl` (en pestaña activa, nueva pestaña o perfil aislado `agent-<id>`),
//   lectura HTTP limpia (`fetchWeb`), consulta de IP pública y búsqueda de conocimiento.
// CÓMO FUNCIONA: Valida destinos con [BrowserSecurityFirewall] contra SSRF/loopback y enfoca
//   `/browser` sin reinyectar `?url=` duplicado sobre el estado ya actualizado en Riverpod.
// POR QUÉ EXISTE: Evita creación doble de pestañas y mantiene aislamiento de perfiles (< 199 líneas).

import 'dart:convert';
import 'dart:io';

import 'package:nanoai/features/account/data/google_account_repository.dart';
import 'package:nanoai/features/browser/domain/browser_privacy_shield_rules.dart';
import 'package:nanoai/features/browser/infrastructure/browser_security_firewall.dart';

import '../../../../../core/router/app_router.dart';
import '../../../../../core/services/nano_runtime_api.dart';
import '../../browser/web_content_formatter.dart';
import '../../browser/web_knowledge_service.dart';

class WebToolHandler {
  final NanoRuntimeApi _runtime;
  final WebContentFormatter _formatter;
  final WebKnowledgeService _knowledgeService;
  final void Function(String url, {bool newTab})? _onOpenInBrowser;
  final void Function(String url, String agentProfile)? _onOpenInAgentProfile;

  WebToolHandler({
    NanoRuntimeApi? runtime,
    WebKnowledgeService knowledgeService = const WebKnowledgeService(),
    WebContentFormatter formatter = const WebContentFormatter(),
    void Function(String url, {bool newTab})? onOpenInBrowser,
    void Function(String url, String agentProfile)? onOpenInAgentProfile,
  }) : _runtime = runtime ?? NanoRuntimeApi.instance,
       _knowledgeService = knowledgeService,
       _formatter = formatter,
       _onOpenInBrowser = onOpenInBrowser,
       _onOpenInAgentProfile = onOpenInAgentProfile;

  /// Abre o navega una URL en Nano Browser sin duplicar pestañas ni perder el perfil aislado.
  Future<String> openUrl(
    String url, {
    String? packageName,
    String? agentProfile,
    bool inApp = true,
    bool newTab = false,
  }) async {
    final raw = url.trim();
    final clean = (!raw.startsWith('http://') && !raw.startsWith('https://'))
        ? 'https://$raw'
        : raw;
    final uri = Uri.tryParse(clean);
    if (uri == null || uri.host.isEmpty) {
      return '[openUrl:failed] URL inválida: "$raw".';
    }
    if (!BrowserSecurityFirewall.isAllowedUrl(clean)) {
      return '[openUrl:blocked] URL bloqueada por el firewall de seguridad de Nano (SSRF/Red privada).';
    }
    if (inApp && (_onOpenInBrowser != null || _onOpenInAgentProfile != null)) {
      final profile = agentProfile?.trim() ?? '';
      if (profile.isNotEmpty && _onOpenInAgentProfile != null) {
        _onOpenInAgentProfile(clean, profile);
      } else {
        _onOpenInBrowser?.call(clean, newTab: newTab);
      }
      try {
        final currentPath = AppRouter.router.routeInformationProvider.value.uri.path;
        if (currentPath != '/browser') {
          AppRouter.router.push('/browser');
        }
      } catch (_) {}
      return profile.isNotEmpty
          ? 'Abriendo $clean en perfil aislado agent-$profile...'
          : 'Navegando a $clean en Nano Browser...';
    }
    final ok = await _runtime.openUrl(clean, packageName: packageName);
    return ok ? 'Abriendo $clean...' : '[openUrl:failed] No se pudo abrir la URL.';
  }

  /// Abre ChatGPT Web en el navegador integrado de Nano con sesión de Google.
  Future<String> launchChatGPT({String? prompt}) async {
    final url = (prompt != null && prompt.trim().isNotEmpty)
        ? 'https://chatgpt.com/?q=${Uri.encodeComponent(prompt.trim())}'
        : 'https://chatgpt.com';
    return openUrl(url, inApp: true, newTab: true);
  }

  /// Abre DeepSeek Web en el navegador integrado de Nano.
  Future<String> launchDeepSeek({String? prompt}) async =>
      openUrl('https://chat.deepseek.com', inApp: true, newTab: true);

  /// Abre Google Gemini Web en el navegador integrado de Nano.
  Future<String> launchGemini({String? prompt}) async =>
      openUrl('https://gemini.google.com', inApp: true, newTab: true);

  /// Consulta y sincroniza la cuenta de Google vinculada en Nano AI.
  Future<String> getGoogleAccountInfo() async {
    try {
      final repo = GoogleAccountRepository();
      final profile = await repo.loadProfile();
      final isOnline = await repo.verifyGoogleConnectivity();
      if (profile.isConnected && profile.email.isNotEmpty) {
        final statusStr = isOnline ? 'Conectada y En línea' : 'Conectada (sin internet)';
        return '👤 Cuenta de Google (Nano AI)\n'
            '• Titular: ${profile.displayName} (${profile.email})\n'
            '• Estado: 🟢 $statusStr\n'
            '• Navegador Web Integrado: ${profile.browserAgentEnabled ? "Activo" : "Inactivo"}';
      }
      return '👤 Cuenta de Google: ⚪ No configurada (${isOnline ? "Red disponible" : "Sin red"}).';
    } catch (e) {
      return '👤 Cuenta de Google: Error al consultar perfil ($e).';
    }
  }

  /// Consulta la dirección IP pública actual del dispositivo.
  Future<String> fetchIp() => fetchWeb('https://api.ipify.org?format=json');

  /// Consulta HTTP directa (GET público con timeout de 10s y limpieza de trackers).
  Future<String> fetchWeb(String rawUrl) async {
    final query = rawUrl.trim();
    if (query.isEmpty) {
      return 'Sintaxis: @web <url>. Ej: @web https://api.ipify.org?format=json';
    }
    final fullUrl = (!query.startsWith('http://') && !query.startsWith('https://'))
        ? 'https://$query'
        : query;
    final parsedUri = Uri.tryParse(fullUrl);
    final uri = parsedUri == null
        ? null
        : BrowserPrivacyShieldRules.stripTrackingParameters(parsedUri);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return '[web:error] URL inválida: "$query".';
    }
    if (!BrowserSecurityFirewall.isAllowedUrl(uri.toString())) {
      return '[web:blocked] URL bloqueada por el firewall de seguridad de Nano.';
    }
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 (Android; Mobile) NanoAgent/1.0');
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml,application/json,text/plain,*/*',
      );
      final response = await request.close().timeout(const Duration(seconds: 10));
      final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
      return _formatter.format(rawBody: body, uri: uri, statusCode: response.statusCode);
    } catch (e) {
      return '[web:error] Fallo de conexión a $uri: $e';
    } finally {
      client?.close(force: true);
    }
  }

  /// Búsqueda y consulta de conocimiento estructurado directamente dentro de Nano.
  Future<String> searchKnowledge(String query) async {
    final q = query.trim();
    if (q.isEmpty) return 'Sintaxis: @buscar <consulta>. Ej: @buscar Linus Torvalds';
    final knowledge = await _knowledgeService.search(q);
    if (knowledge.found) return knowledge.toChatResponse();
    final encoded = Uri.encodeComponent(q);
    return '### 🔍 Búsqueda: "$q"\n\n'
        'No se encontró extracto directo.\n'
        '* Abrir en Nano Browser: `@url https://www.google.com/search?q=$encoded`';
  }
}
