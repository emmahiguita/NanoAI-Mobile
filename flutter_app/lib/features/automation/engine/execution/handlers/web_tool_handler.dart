import 'dart:convert';
import 'dart:io';

import 'package:nanoai/features/account/data/google_account_repository.dart';
import 'package:nanoai/features/browser/domain/browser_privacy_shield_rules.dart';
import 'package:nanoai/features/browser/infrastructure/browser_security_firewall.dart';

import '../../../../../core/router/app_router.dart';
import '../../../../../core/services/nano_runtime_api.dart';
import '../../browser/web_content_formatter.dart';
import '../../browser/web_knowledge_service.dart';

/// Manejador de herramientas web y búsqueda (SRP).
/// Navegación URL (incluye aislamiento por perfil de agente `agent-<id>`),
/// consulta web formateada, detección de IP y búsqueda de conocimiento in-app.
class WebToolHandler {
  final NanoRuntimeApi _runtime;
  final WebKnowledgeService _knowledgeService;
  final WebContentFormatter _formatter;
  final void Function(String url)? _onOpenInBrowser;
  final void Function(String url, String agentProfile)? _onOpenInAgentProfile;

  WebToolHandler({
    NanoRuntimeApi? runtime,
    WebKnowledgeService knowledgeService = const WebKnowledgeService(),
    WebContentFormatter formatter = const WebContentFormatter(),
    void Function(String url)? onOpenInBrowser,
    void Function(String url, String agentProfile)? onOpenInAgentProfile,
  }) : _runtime = runtime ?? NanoRuntimeApi.instance,
       _knowledgeService = knowledgeService,
       _formatter = formatter,
       _onOpenInBrowser = onOpenInBrowser,
       _onOpenInAgentProfile = onOpenInAgentProfile;

  /// Abre una URL en Nano Browser (opcionalmente en perfil aislado `agent-<id>`).
  Future<String> openUrl(
    String url, {
    String? packageName,
    String? agentProfile,
    bool inApp = true,
  }) async {
    final clean = url.trim();
    final uri = Uri.tryParse(clean);
    if (uri == null ||
        (!clean.startsWith('http://') && !clean.startsWith('https://'))) {
      return '[openUrl:failed] La URL debe comenzar con http:// o https://.';
    }
    if (!BrowserSecurityFirewall.isAllowedUrl(clean)) {
      return '[openUrl:blocked] La URL fue bloqueada por el firewall de seguridad de Nano (SSRF/Red privada/Loopback/Puerto interno no permitido).';
    }
    if (inApp) {
      final profile = agentProfile?.trim() ?? '';
      if (profile.isNotEmpty && _onOpenInAgentProfile != null) {
        _onOpenInAgentProfile(clean, profile);
      } else {
        _onOpenInBrowser?.call(clean);
      }
      try {
        final currentPath = AppRouter.router.routeInformationProvider.value.uri.path;
        if (currentPath != '/browser') {
          AppRouter.router.push('/browser?url=${Uri.encodeComponent(clean)}');
        }
        return profile.isNotEmpty
            ? 'Abriendo $clean en perfil aislado agent-$profile...'
            : 'Abriendo $clean en el navegador integrado de Nano...';
      } catch (_) {}
    }
    final ok = await _runtime.openUrl(clean, packageName: packageName);
    return ok ? 'Abriendo $clean...' : '[openUrl:failed] No se pudo abrir la URL.';
  }

  /// Abre ChatGPT Web en el navegador integrado de Nano con sesión de Google (Sin API Key).
  Future<String> launchChatGPT({String? prompt}) async {
    final url = (prompt != null && prompt.trim().isNotEmpty)
        ? 'https://chatgpt.com/?q=${Uri.encodeComponent(prompt.trim())}'
        : 'https://chatgpt.com';
    return openUrl(url, inApp: true);
  }

  /// Abre DeepSeek Web en el navegador integrado de Nano (Sin API Key).
  Future<String> launchDeepSeek({String? prompt}) async =>
      openUrl('https://chat.deepseek.com', inApp: true);

  /// Abre Google Gemini Web en el navegador integrado de Nano con sesión Google (Sin API Key).
  Future<String> launchGemini({String? prompt}) async =>
      openUrl('https://gemini.google.com', inApp: true);

  /// Consulta y sincroniza la cuenta de Google vinculada en Nano AI.
  Future<String> getGoogleAccountInfo() async {
    try {
      final repo = GoogleAccountRepository();
      final profile = await repo.loadProfile();
      final isOnline = await repo.verifyGoogleConnectivity();
      if (profile.isConnected && profile.email.isNotEmpty) {
        final statusStr = isOnline
            ? 'Conectada y En línea'
            : 'Conectada (sin conexión a internet)';
        return '👤 Cuenta de Google (Nano AI)\n\n'
            '• Titular: ${profile.displayName}\n'
            '• Correo: ${profile.email}\n'
            '• Estado: 🟢 $statusStr\n'
            '• Servicios de Navegador & Web (Sin API Keys):\n'
            '  - 🌐 Navegador Web Integrado: ${profile.browserAgentEnabled ? "Activo" : "Inactivo"}\n'
            '  - 🔍 Búsqueda Web Google: ${profile.googleSearchEnabled ? "Activo" : "Inactivo"}\n'
            '  - ☁️ Sincronización On-Device: ${profile.cloudSyncEnabled ? "Activo" : "Inactivo"}\n'
            '• Última sincronización: ${profile.lastSynced?.toLocal().toString().split(".")[0] ?? "Sin sincronizaciones previas"}';
      }
      return '👤 Cuenta de Google (Nano AI)\n\n'
          '• Estado: ⚪ No configurada\n'
          '• Conectividad a servidores Google: ${isOnline ? "🟢 Disponible" : "🔴 Sin conexión"}\n'
          '• Servicios Web: Requiere vincular cuenta en Ajustes para sincronización.';
    } catch (e) {
      return '👤 Cuenta de Google (Nano AI)\n\n'
          '• Estado: ⚪ No configurada / Error al consultar perfil: $e';
    }
  }

  /// Consulta la dirección IP pública actual del dispositivo y la formatea limpiamente.
  Future<String> fetchIp() => fetchWeb('https://api.ipify.org?format=json');

  /// Consulta HTTP en vivo a internet (GET público con timeout de 10s).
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
      return '[web:blocked] La URL fue bloqueada por el firewall de seguridad de Nano.';
    }
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Android; Mobile) NanoAgent/1.0',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml,application/json,text/plain,*/*',
      );
      final response = await request.close().timeout(const Duration(seconds: 10));
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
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
    if (q.isEmpty) {
      return 'Sintaxis: @buscar <consulta>. Ej: @buscar Linus Torvalds';
    }
    final knowledge = await _knowledgeService.search(q);
    if (knowledge.found) return knowledge.toChatResponse();
    final encoded = Uri.encodeComponent(q);
    return '### 🔍 Búsqueda: "$q"\n\n'
        'No se encontró un extracto enciclopédico directo en internet para esta consulta.\n\n'
        '* Puedes abrir los resultados en Chrome: `@url https://www.google.com/search?q=$encoded`\n'
        '* O consultar una página web directamente con: `@web <url>`';
  }
}
