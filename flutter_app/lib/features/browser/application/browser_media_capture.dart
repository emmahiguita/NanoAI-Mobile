// browser_media_capture.dart — Detector de video, audio y fotos descargables de la página activa.
// QUÉ HACE:
// Ejecuta un escaneo DOM en el WebView y devuelve candidatos descargables (URL directa,
// `og:video/audio/image`, JSON-LD, enlaces de media e imágenes visibles), sin alterar la página.
//
// CÓMO FUNCIONA:
// `scan` inyecta un script autocontenido con `callAsyncJavaScript` y parsea el JSON resultante.
// La descarga real la sigue haciendo `BrowserDownloadPrompt` con firewall, inspección y guardado.

library;

import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Tipo de recurso detectado para elegir icono, extensión y MIME.
enum BrowserMediaKind { video, audio, image }

/// Candidato descargable encontrado en la página, con etiqueta legible opcional.
class BrowserMediaCandidate {
  const BrowserMediaCandidate({
    required this.url,
    required this.kind,
    this.label,
  });

  /// URL absoluta (`https:`, `blob:` o `data:`).
  final String url;

  /// Naturaleza del recurso detectado.
  final BrowserMediaKind kind;

  /// Título, alt o nombre sugerido leído del DOM.
  final String? label;

  /// Indica si la URL es `blob:`/`data:` y requiere el extensor inline existente.
  bool get isInlineScheme {
    final scheme = Uri.tryParse(url)?.scheme.toLowerCase() ?? '';
    return scheme == 'blob' || scheme == 'data';
  }
}

/// Escanea la página y resuelve nombres/MIME para el flujo de descarga seguro.
abstract final class BrowserMediaCapture {
  const BrowserMediaCapture._();

  /// Devuelve hasta 24 candidatos únicos; nunca lanza para no bloquear el menú.
  static Future<List<BrowserMediaCandidate>> scan(
    InAppWebViewController controller,
  ) async {
    try {
      final result = await controller.callAsyncJavaScript(
        functionBody: _scanScript,
      );
      final raw = result?.value;
      final text = raw is String ? raw : (raw == null ? '' : jsonEncode(raw));
      if (text.isEmpty) return const [];
      final decoded = jsonDecode(text);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) {
            final url = (item['url'] ?? '').toString();
            final kind = switch ((item['kind'] ?? '').toString()) {
              'audio' => BrowserMediaKind.audio,
              'image' => BrowserMediaKind.image,
              _ => BrowserMediaKind.video,
            };
            final label = (item['label'] ?? '').toString();
            return BrowserMediaCandidate(
              url: url,
              kind: kind,
              label: label.isEmpty ? null : label,
            );
          })
          .where((candidate) => candidate.url.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Traduce la extensión de la URL a un MIME útil para nombrar y validar el archivo.
  static String? mimeForUri(Uri uri) {
    final ext = uri.path.split('.').last.toLowerCase();
    return switch (ext) {
      'mp4' => 'video/mp4',
      'webm' => 'video/webm',
      'm4v' => 'video/x-m4v',
      'm4a' => 'audio/mp4',
      'mp3' => 'audio/mpeg',
      'ogg' => 'audio/ogg',
      'opus' => 'audio/opus',
      'wav' => 'audio/wav',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => null,
    };
  }

  /// Propone un nombre seguro con extensión coherente cuando la URL no la trae.
  static String suggestedName(BrowserMediaCandidate candidate, Uri? page) {
    final uri = Uri.tryParse(candidate.url);
    var name = (uri != null && uri.pathSegments.isNotEmpty)
        ? uri.pathSegments.last
        : '';
    if (name.isEmpty || !name.contains('.')) {
      final stamp = DateTime.now().millisecondsSinceEpoch.toString();
      final host = (page?.host ?? '').replaceAll(RegExp(r'[^a-z0-9.]'), '');
      final prefix = host.isEmpty ? candidate.kind.name : host;
      name = 'nano_${prefix}_${stamp.substring(stamp.length - 6)}'
          '.${_extensionFor(candidate.kind)}';
    }
    // Reemplaza separadores y controles para evitar rutas inválidas en Android.
    return name.replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_');
  }

  static String _extensionFor(BrowserMediaKind kind) => switch (kind) {
    BrowserMediaKind.video => 'mp4',
    BrowserMediaKind.audio => 'm4a',
    BrowserMediaKind.image => 'jpg',
  };

  /// Script autocontenido: prioriza el media en curso, metadatos y enlaces directos.
  static const String _scanScript = r'''
  const out = [];
  const seen = new Set();
  const absolute = (value) => {
    if (!value) return '';
    try { return new URL(value, location.href).href; } catch (_) { return ''; }
  };
  const push = (url, kind, label) => {
    const resolved = absolute(url);
    if (!resolved) return;
    if (!/^(https?|blob|data):/i.test(resolved)) return;
    if (/^data:/i.test(resolved) && kind !== 'image') return;
    if (/\.(m3u8|mpd)(\?|#|$)/i.test(resolved)) return;
    const key = kind + '|' + resolved;
    if (seen.has(key)) return;
    seen.add(key);
    out.push({
      url: resolved,
      kind: kind,
      label: String(label || '').replace(/\s+/g, ' ').trim().slice(0, 120)
    });
  };
  document.querySelectorAll('video,audio').forEach((media) => {
    const kind = media.tagName === 'AUDIO' ? 'audio' : 'video';
    push(media.currentSrc || media.src || '', kind,
      media.getAttribute('title') || media.getAttribute('aria-label') || document.title || '');
  });
  document.querySelectorAll('video source,audio source').forEach((source) => {
    const parent = source.parentElement;
    const kind = parent && parent.tagName === 'AUDIO' ? 'audio' : 'video';
    push(source.src || source.getAttribute('src') || '', kind, '');
  });
  [
    ['meta[property="og:video"]', 'video'],
    ['meta[property="og:video:url"]', 'video'],
    ['meta[property="og:video:secure_url"]', 'video'],
    ['meta[name="twitter:player:stream"]', 'video'],
    ['meta[property="og:audio"]', 'audio'],
    ['meta[property="og:audio:url"]', 'audio'],
    ['meta[property="og:image"]', 'image'],
    ['meta[name="twitter:image"]', 'image']
  ].forEach((entry) => {
    const node = document.querySelector(entry[0]);
    if (node) push(node.getAttribute('content') || '', entry[1], document.title || '');
  });
  document.querySelectorAll('script[type="application/ld+json"]').forEach((node) => {
    try {
      const walk = (value) => {
        if (!value || typeof value !== 'object') return;
        if (Array.isArray(value)) { value.forEach(walk); return; }
        const media = value.contentUrl || value.embedUrl;
        if (typeof media === 'string') push(media, 'video', value.name || document.title || '');
        Object.values(value).forEach(walk);
      };
      walk(JSON.parse(node.textContent || '{}'));
    } catch (_) {}
  });
  document.querySelectorAll('a[href]').forEach((anchor) => {
    const href = anchor.getAttribute('href') || '';
    const isImage = /\.(jpg|jpeg|png|webp|gif)(\?|#|$)/i.test(href);
    const isAudio = /\.(m4a|mp3|ogg|opus|wav)(\?|#|$)/i.test(href);
    const isVideo = /\.(mp4|webm|m4v)(\?|#|$)/i.test(href);
    if (!isImage && !isAudio && !isVideo) return;
    push(href, isImage ? 'image' : (isAudio ? 'audio' : 'video'),
      anchor.textContent || anchor.getAttribute('title') || '');
  });
  document.querySelectorAll('img').forEach((img) => {
    if (Math.max(img.naturalWidth || 0, img.width || 0) < 240) return;
    push(img.currentSrc || img.src || '', 'image', img.alt || '');
  });
  return JSON.stringify(out.slice(0, 24));
  ''';
}
