import 'dart:convert';
import 'dart:io';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Resultado de inspección de identidad de Google en el navegador integrado.
class ProbedGoogleIdentity {
  final String email;
  final String displayName;
  final String? avatarUrl;

  const ProbedGoogleIdentity({
    required this.email,
    required this.displayName,
    this.avatarUrl,
  });

  bool get hasEmail => email.trim().contains('@');
}

/// Extrae la identidad de la cuenta de Google autenticada desde el DOM del WebView
/// o desde las cookies activas de sesión en `accounts.google.com`.
class BrowserGoogleIdentityProbe {
  const BrowserGoogleIdentityProbe._();

  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',
  );

  /// Script DOM seguro para extraer correo, nombre y avatar en dominios Google.
  static const String _domExtractScript = '''
  (function() {
    try {
      var email = '';
      var name = '';
      var avatar = '';
      var emailRe = /[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}/;

      var dataEl = document.querySelector('[data-email], [data-identifier], [data-authuser], [data-profile-identifier]');
      if (dataEl) {
        email = (dataEl.getAttribute('data-email') || dataEl.getAttribute('data-identifier') || dataEl.getAttribute('data-authuser') || dataEl.getAttribute('data-profile-identifier') || '').trim();
        name = (dataEl.getAttribute('data-name') || dataEl.getAttribute('aria-label') || '').trim();
      }

      if (!email) {
        var ariaNodes = document.querySelectorAll('a[aria-label*="@"], button[aria-label*="@"], div[aria-label*="@"], span[aria-label*="@"], img[aria-label*="@"]');
        for (var i = 0; i < ariaNodes.length; i++) {
          var label = ariaNodes[i].getAttribute('aria-label') || '';
          var m = label.match(emailRe);
          if (m) {
            email = m[0];
            var clean = label.replace(m[0], '').replace(/[():]/g, ' ').replace(/Cuenta de Google|Google Account/gi, '').trim();
            if (clean && !name) name = clean;
            break;
          }
        }
      }

      if (!email) {
        var links = document.querySelectorAll('a[href*="SignOutOptions"], a[href*="accounts.google.com"]');
        for (var j = 0; j < links.length; j++) {
          var href = links[j].getAttribute('href') || '';
          var mHref = href.match(emailRe);
          if (mHref) {
            email = mHref[0];
            break;
          }
        }
      }

      if (!email && document.body) {
        var bodyMatches = (document.body.innerText || '').match(emailRe);
        if (bodyMatches && bodyMatches.length > 0) email = bodyMatches[0];
      }

      if (!email) {
        var inputEl = document.querySelector('input[type="email"], input[name="identifier"]');
        if (inputEl && inputEl.value && emailRe.test(inputEl.value)) {
          email = inputEl.value.trim().match(emailRe)[0];
        }
      }

      var imgEl = document.querySelector('a[aria-label*="@"] img, img[src*="googleusercontent.com"]');
      if (imgEl && imgEl.src) {
        avatar = imgEl.src;
      }

      return JSON.stringify({ email: email, name: name, avatar: avatar });
    } catch (e) {
      return '{}';
    }
  })();
  ''';

  /// Inspecciona el DOM de una página de Google para leer correo, nombre y avatar.
  static Future<ProbedGoogleIdentity?> extractFromDom(
    InAppWebViewController controller,
  ) async {
    try {
      final raw = await controller.evaluateJavascript(
        source: _domExtractScript,
      );
      if (raw == null) return null;
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map) return null;
      final email = (decoded['email']?.toString() ?? '').trim().toLowerCase();
      if (!_emailRegex.hasMatch(email)) return null;
      final rawName = (decoded['name']?.toString() ?? '').trim();
      final avatar = (decoded['avatar']?.toString() ?? '').trim();
      final displayName = rawName.isNotEmpty && !rawName.contains('@')
          ? rawName
          : _formatNameFromEmail(email);
      return ProbedGoogleIdentity(
        email: email,
        displayName: displayName,
        avatarUrl: avatar.isEmpty ? null : avatar,
      );
    } catch (_) {
      return null;
    }
  }

  /// Consulta `ListAccounts` con las cookies del WebView para resolver el correo activo.
  static Future<ProbedGoogleIdentity?> fetchFromCookies(
    String cookieHeader,
  ) async {
    if (cookieHeader.trim().isEmpty) return null;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        'https://accounts.google.com/ListAccounts?gpsia=1&source=ogb&mo=1&origin=https://www.google.com',
      );
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
      // Las cookies de esta consulta quedan limitadas al origen de Google.
      req.followRedirects = true;
      req.maxRedirects = 5;
      req.headers.set(HttpHeaders.cookieHeader, cookieHeader);
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Mobile Safari/537.36',
      );
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode != HttpStatus.ok) return null;
      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 4));
      final match = _emailRegex.firstMatch(body);
      if (match == null) return null;
      final email = match.group(0)!.toLowerCase();
      return ProbedGoogleIdentity(
        email: email,
        displayName: _formatNameFromEmail(email),
      );
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static String _formatNameFromEmail(String email) {
    final local = email
        .split('@')
        .first
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .trim();
    if (local.isEmpty) return 'Cuenta de Google';
    return local
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}
