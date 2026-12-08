/// QUÉ HACE:
/// Valida la relación de confianza entre esquemas de aplicaciones externas
/// (whatsapp, tg, snssdk/tiktok, instagram, etc.), proveedores OAuth federados
/// y el origen web emisor.
///
/// CÓMO FUNCIONA:
/// Comprueba listas blancas de hosts OAuth (incluyendo dominios regionales con
/// expresión regular anclada) y verifica que un deep link hacia una app externa
/// provenga de su propio dominio oficial antes de permitir su apertura automática.
///
/// POR QUÉ:
/// Extrae la responsabilidad de validación de orígenes de `BrowserNavigationPolicy`
/// para mantener ambos archivos por debajo de 200 líneas y prevenir secuestros de
/// intent o popups no autorizados.
class BrowserSchemeOriginTrust {
  const BrowserSchemeOriginTrust._();

  static const Set<String> tikTokSchemes = {
    'snssdk1340',
    'snssdk1180',
    'snssdk1233',
    'tiktok',
  };

  /// Hosts de proveedores de identidad federada (OAuth) y auth de chats IA que requieren `window.open`.
  static const Set<String> _oAuthProviderHosts = {
    'accounts.google.com',
    'accounts.youtube.com',
    'appleid.apple.com',
    'github.com',
    'login.microsoftonline.com',
    'login.live.com',
    'facebook.com',
    'fb.com',
    'auth.openai.com',
    'auth0.openai.com',
    'openai.com',
    'chatgpt.com',
    'claude.ai',
    'deepseek.com',
    'perplexity.ai',
  };

  /// Determina si el host pertenece a un proveedor OAuth o chat IA que abre popups asíncronos.
  static bool isAuthCapableHost(String? host) {
    final h = (host ?? '').trim().toLowerCase();
    if (h.isEmpty) return false;
    return isOAuthProviderHost(h) ||
        h == 'gemini.google.com' ||
        h.endsWith('.openai.com') ||
        h.endsWith('.chatgpt.com') ||
        h.endsWith('.deepseek.com') ||
        h.endsWith('.claude.ai') ||
        h.endsWith('.perplexity.ai') ||
        h.endsWith('.moonshot.cn') ||
        h.endsWith('.qwen.ai') ||
        h.endsWith('.mistral.ai');
  }

  /// Variantes regionales bajo dominios raíz oficiales (ancla `$` evita sufijos falsos).
  static final RegExp _oAuthRegionalHostPattern = RegExp(
    r'^(accounts\.google\.[a-z]{2,3}(\.[a-z]{2,3})?'
    r'|login\.microsoftonline\.[a-z]{2,3})$',
  );

  /// Determina si un esquema corresponde a TikTok (ej. snssdk1340).
  static bool isTikTokScheme(String scheme) {
    final s = scheme.trim().toLowerCase();
    return tikTokSchemes.contains(s) || s.startsWith('snssdk');
  }

  /// Determina si el host pertenece a un proveedor OAuth federado permitido.
  static bool isOAuthProviderHost(String host) {
    final h = host.trim().toLowerCase();
    if (h.isEmpty) return false;
    for (final p in _oAuthProviderHosts) {
      if (h == p || h.endsWith('.$p')) return true;
    }
    return _oAuthRegionalHostPattern.hasMatch(h);
  }

  /// Extrae el host normalizado desde una URL o dominio de origen; devuelve vacío si no es válido.
  static String _extractOriginHost(String origin) {
    final clean = origin.trim().toLowerCase();
    if (clean.isEmpty) return '';
    final uri = Uri.tryParse(clean);
    if (uri != null && uri.host.isNotEmpty) return uri.host.toLowerCase();
    if (!clean.contains('/') && !clean.contains(':') && !clean.contains(' ')) {
      return clean;
    }
    return '';
  }

  static bool _matchesDomain(String host, String domain) =>
      host == domain || host.endsWith('.$domain');

  /// Determina si el origen web corresponde a TikTok mediante coincidencia estricta de host.
  static bool isTikTokOrigin(String origin) {
    final host = _extractOriginHost(origin);
    return host.isNotEmpty && _matchesDomain(host, 'tiktok.com');
  }

  /// Verifica si el esquema solicitado tiene relación legítima con el origen web emisor.
  static bool isTrustedSchemeForOrigin({
    required String scheme,
    required String origin,
  }) {
    final s = scheme.trim().toLowerCase();
    final host = _extractOriginHost(origin);
    if (host.isEmpty) return false;

    if (isTikTokScheme(s)) return _matchesDomain(host, 'tiktok.com');
    if (s == 'whatsapp') {
      return _matchesDomain(host, 'whatsapp.com') || _matchesDomain(host, 'wa.me');
    }
    if (s == 'tg' || s == 'telegram') {
      return _matchesDomain(host, 'telegram.org') || _matchesDomain(host, 't.me');
    }
    if (s == 'facebook' || s == 'fb') {
      return _matchesDomain(host, 'facebook.com') ||
          _matchesDomain(host, 'fb.com');
    }
    if (s == 'fb-messenger') {
      return _matchesDomain(host, 'facebook.com') ||
          _matchesDomain(host, 'messenger.com');
    }
    if (s == 'instagram') return _matchesDomain(host, 'instagram.com');
    if (s == 'twitter' || s == 'x') {
      return _matchesDomain(host, 'twitter.com') || _matchesDomain(host, 'x.com');
    }
    if (s == 'youtube' || s == 'vnd.youtube') {
      return _matchesDomain(host, 'youtube.com') || _matchesDomain(host, 'youtu.be');
    }
    return false;
  }
}
