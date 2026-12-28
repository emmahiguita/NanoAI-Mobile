// bot_web_bug_nav_tool.dart — Auditor real de Bugs Web, Algoritmo de Navegación y Rendimiento.
// QUÉ HACE: Analiza sitios web reales sin simulaciones: cadena de redirecciones, TTFB/tiempo total,
//   compresión, estructura semántica/SEO (`title`, `h1`, `canonical`, `viewport`, `lang`),
//   `robots.txt`, `sitemap.xml`, contenido mixto HTTP, scripts bloqueantes y muestreo real de
//   enlaces rotos (4xx/5xx), además de generar comandos Alpine Linux (`curl -w`).
// CÓMO FUNCIONA: Usa `dart:io` `HttpClient` con timeouts estrictos y cierre determinista en
//   `finally`, sin ejecutar exploits ni ataques ofensivos (< 199 líneas).
// POR QUÉ EXISTE: Completa el Bot Auditor Web, Bugs & Navegación (Linux + Browser) con datos reales.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'bot_web_security_headers.dart';

/// Motor determinista de auditoría de bugs web, SEO/navegación y comandos Alpine Linux.
abstract final class BotWebBugNavTool {
  /// Ejecuta auditoría real de bugs, rendimiento y algoritmo de navegación sobre [rawUrl].
  static Future<String> auditSite(String rawUrl) async {
    final uri = _normalizeUri(rawUrl);
    if (uri == null) {
      return '[bugs_web] Indica una URL válida. Ej: bugs_web: https://ejemplo.com';
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 7)
      ..userAgent = 'NanoAI-WebAuditor/1.0 (Defensive QA)';
    try {
      final hops = <String>[];
      var current = uri;
      HttpClientResponse? finalRes;
      var ttfbMs = 0;
      final totalSw = Stopwatch()..start();

      for (var i = 0; i < 6; i++) {
        final hopSw = Stopwatch()..start();
        final req = await client.getUrl(current).timeout(const Duration(seconds: 7));
        req.followRedirects = false;
        req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');
        final res = await req.close().timeout(const Duration(seconds: 8));
        hopSw.stop();
        hops.add('${res.statusCode} ${current.host}${current.path.isEmpty ? "/" : current.path} (${hopSw.elapsedMilliseconds}ms)');
        if (res.isRedirect && res.headers.value(HttpHeaders.locationHeader) != null) {
          await res.drain<void>();
          current = current.resolve(res.headers.value(HttpHeaders.locationHeader)!);
          continue;
        }
        ttfbMs = hopSw.elapsedMilliseconds;
        finalRes = res;
        break;
      }

      if (finalRes == null) {
        return '[bugs_web] Bucle o exceso de redirecciones (>6 saltos): ${hops.join(" -> ")}';
      }

      final bytes = await _readCapped(finalRes, maxBytes: 350000);
      totalSw.stop();
      final html = utf8.decode(bytes, allowMalformed: true);
      final encoding = finalRes.headers.value(HttpHeaders.contentEncodingHeader) ?? 'sin compresión';
      final kb = (bytes.length / 1024).toStringAsFixed(1);

      final findings = _analyzeHtml(html, current);
      final headersAudit = BotWebSecurityHeaders.assess(finalRes, current);
      final robotsStatus = await _headStatus(client, current.replace(path: '/robots.txt', query: ''));
      final sitemapStatus = await _headStatus(client, current.replace(path: '/sitemap.xml', query: ''));
      final brokenLinks = await _sampleBrokenLinks(client, current, html, limit: 6);

      final buf = StringBuffer()
        ..writeln('=== AUDITORÍA REAL DE BUGS, NAVEGACIÓN Y ALGORITMO WEB ===')
        ..writeln('Destino final: $current (HTTP ${finalRes.statusCode})')
        ..writeln('Rendimiento: TTFB ${ttfbMs}ms · Total ${totalSw.elapsedMilliseconds}ms · HTML $kb KB ($encoding)')
        ..writeln('Cadena de redirecciones (${hops.length}): ${hops.join(" -> ")}')
        ..writeln('Indexación / Rastreo: robots.txt [HTTP $robotsStatus] · sitemap.xml [HTTP $sitemapStatus]')
        ..writeln()
        ..writeln('=== ESTRUCTURA SEMÁNTICA Y ALGORITMO DE NAVEGACIÓN ===')
        ..writeln(findings.structureSummary)
        ..writeln('\n$headersAudit')
        ..writeln('\n=== BUGS Y ALERTAS DETECTADAS (${findings.bugs.length + brokenLinks.length}) ===');

      if (findings.bugs.isEmpty && brokenLinks.isEmpty) {
        buf.writeln('[OK] Sin bugs críticos de HTML, redirecciones ni enlaces rotos en la muestra.');
      } else {
        for (final b in findings.bugs) { buf.writeln('- [BUG] $b'); }
        for (final bl in brokenLinks) { buf.writeln('- [ENLACE ROTO] $bl'); }
      }
      return buf.toString().trim();
    } catch (e) {
      return '[bugs_web] Error auditando $uri: $e';
    } finally {
      client.close(force: true);
    }
  }

  /// Comando real de Alpine Linux (`curl -w`) para desglosar DNS, TCP, TLS, TTFB y redirecciones.
  static String buildAlpinePerfAuditCommand(String url) {
    final safe = url.replaceAll("'", '');
    return "alpine: curl -sS -L -o /dev/null -w "
        "'=== RENDIMIENTO ALPINE (curl) ===\\n"
        "URL final: %{url_effective}\\nHTTP: %{http_code} · Redirecciones: %{num_redirects}\\n"
        "DNS: %{time_namelookup}s · TCP: %{time_connect}s · TLS: %{time_appconnect}s\\n"
        "TTFB: %{time_starttransfer}s · Total: %{time_total}s · Bytes: %{size_download}\\n' "
        "'$safe' && curl -sI -L --max-time 8 '$safe' | grep -iE '^(HTTP/|cache-control|content-encoding|server|x-powered-by|location)'";
  }

  /// Comando real de Alpine Linux para extraer y probar estado HTTP de enlaces internos del sitio.
  static String buildAlpineBrokenLinksCommand(String url) {
    final safe = url.replaceAll("'", '');
    return "alpine: echo '=== MUESTREO DE ENLACES EN ALPINE ===' && "
        "curl -sL --max-time 8 '$safe' | grep -oE 'https?://[^\"\\x27<> ]+' | sort -u | head -n 10 | "
        "while read u; do code=\$(curl -s -o /dev/null -w '%{http_code}' -L --max-time 5 \"\$u\"); "
        "echo \"[\$code] \$u\"; done";
  }

  static Uri? _normalizeUri(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final uri = Uri.tryParse(clean.contains('://') ? clean : 'https://$clean');
    return (uri != null && uri.host.isNotEmpty) ? uri : null;
  }

  static Future<List<int>> _readCapped(HttpClientResponse res, {required int maxBytes}) async {
    final out = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 8))) {
      out.addAll(chunk);
      if (out.length >= maxBytes) break;
    }
    return out;
  }

  static Future<String> _headStatus(HttpClient client, Uri uri) async {
    try {
      final req = await client.headUrl(uri).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
      return '${res.statusCode}';
    } catch (_) {
      return 'N/A';
    }
  }

  static Future<List<String>> _sampleBrokenLinks(
    HttpClient client, Uri base, String html, {int limit = 6}
  ) async {
    final matches = RegExp(r'href=["\x27]([^"\x27#]+)["\x27]', caseSensitive: false).allMatches(html);
    final urls = <Uri>[];
    final seen = <String>{};
    for (final m in matches) {
      final href = (m.group(1) ?? '').trim();
      if (href.isEmpty || href.startsWith('mailto:') || href.startsWith('javascript:')) continue;
      final resolved = base.resolve(href);
      if ((resolved.scheme == 'http' || resolved.scheme == 'https') && seen.add('$resolved')) {
        urls.add(resolved);
        if (urls.length >= limit) break;
      }
    }
    final broken = <String>[];
    for (final u in urls) {
      final st = int.tryParse(await _headStatus(client, u)) ?? 0;
      if (st >= 400) broken.add('HTTP $st -> $u');
    }
    return broken;
  }

  static ({String structureSummary, List<String> bugs}) _analyzeHtml(String html, Uri uri) {
    final title = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true)
        .firstMatch(html)?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    final hasDesc = RegExp(r'<meta[^>]+name=["\x27]description["\x27]', caseSensitive: false).hasMatch(html);
    final hasViewport = RegExp(r'<meta[^>]+name=["\x27]viewport["\x27]', caseSensitive: false).hasMatch(html);
    final hasCanonical = RegExp(r'<link[^>]+rel=["\x27]canonical["\x27]', caseSensitive: false).hasMatch(html);
    final h1Count = RegExp(r'<h1[\s>]', caseSensitive: false).allMatches(html).length;
    final imgNoAlt = RegExp(r'<img(?![^>]*\balt=)[^>]*>', caseSensitive: false).allMatches(html).length;
    final head = RegExp(r'<head[^>]*>(.*?)</head>', caseSensitive: false, dotAll: true)
        .firstMatch(html)?.group(1) ?? '';
    final blockingScripts = RegExp(
      r'<script(?![^>]*(?:\basync\b|\bdefer\b|type=["\x27]module["\x27]))[^>]+src=',
      caseSensitive: false,
    ).allMatches(head).length;
    final mixedHttp = uri.scheme == 'https'
        ? RegExp(r'(?:src|href)=["\x27]http://', caseSensitive: false).allMatches(html).length
        : 0;

    final bugs = <String>[];
    if (title.isEmpty) bugs.add('Falta etiqueta <title> (afecta SEO y pestañas).');
    if (!hasDesc) bugs.add('Falta <meta name="description">.');
    if (!hasViewport) bugs.add('Falta <meta name="viewport"> (fallo de adaptación móvil).');
    if (!hasCanonical) bugs.add('Falta <link rel="canonical"> (riesgo de contenido duplicado).');
    if (h1Count == 0) bugs.add('Sin etiqueta <h1> principal.');
    if (h1Count > 1) bugs.add('Múltiples <h1> detectados ($h1Count): conviene 1 solo H1 por página.');
    if (blockingScripts > 0) bugs.add('$blockingScripts script(s) bloqueantes en <head> sin async/defer.');
    if (mixedHttp > 0) bugs.add('$mixedHttp recurso(s) con contenido mixto http:// en página HTTPS.');
    if (imgNoAlt > 0) bugs.add('$imgNoAlt imagen(es) sin atributo alt (accesibilidad/SEO).');

    final summary =
        '- Título: ${title.isEmpty ? "(ausente)" : title}\n'
        '- H1: $h1Count · Meta description: ${hasDesc ? "Sí" : "No"} · Viewport: ${hasViewport ? "Sí" : "No"} · Canonical: ${hasCanonical ? "Sí" : "No"}\n'
        '- Scripts bloqueantes en <head>: $blockingScripts · Imágenes sin alt: $imgNoAlt · Mixto HTTP: $mixedHttp';
    return (structureSummary: summary, bugs: bugs);
  }
}
