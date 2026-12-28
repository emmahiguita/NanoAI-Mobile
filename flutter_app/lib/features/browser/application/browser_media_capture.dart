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

part 'browser_media_capture_script.part.dart';

/// Tipo de recurso detectado para elegir icono, extensión y MIME.
enum BrowserMediaKind { video, audio, image }

/// Candidato descargable encontrado en la página, con etiqueta, nombre y MIME opcionales.
class BrowserMediaCandidate {
  const BrowserMediaCandidate({
    required this.url,
    required this.kind,
    this.label,
    this.filename,
    this.mimeType,
  });

  /// URL absoluta (`https:`, `blob:` o `data:`).
  final String url;

  /// Naturaleza del recurso detectado.
  final BrowserMediaKind kind;

  /// Título, alt o calidad legible.
  final String? label;

  /// Nombre real sugerido por el resolver nativo (ej. título de canción + extensión).
  final String? filename;

  /// Tipo MIME real del flujo (`audio/mp4`, `video/mp4`, `audio/mpeg`, etc.).
  final String? mimeType;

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
        functionBody: _browserMediaScanScript,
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
            final filename = (item['filename'] ?? '').toString();
            final mimeType = (item['mimeType'] ?? '').toString();
            return BrowserMediaCandidate(
              url: url,
              kind: kind,
              label: label.isEmpty ? null : label,
              filename: filename.isEmpty ? null : filename,
              mimeType: mimeType.isEmpty ? null : mimeType,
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

  /// Propone un nombre seguro priorizando el título/filename real del resolver nativo.
  static String suggestedName(BrowserMediaCandidate candidate, Uri? page) {
    final preferred = candidate.filename?.trim() ?? '';
    if (preferred.isNotEmpty && preferred.contains('.')) {
      return preferred.replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_');
    }
    final uri = Uri.tryParse(candidate.url);
    var name = (uri != null && uri.pathSegments.isNotEmpty)
        ? uri.pathSegments.last
        : '';
    if (name.isEmpty || !name.contains('.')) {
      final cleanLabel = (candidate.label ?? '')
          .split('·')
          .first
          .replaceAll(RegExp(r'[^\w\- ]+'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final stamp = DateTime.now().millisecondsSinceEpoch.toString();
      final prefix = cleanLabel.length >= 3
          ? cleanLabel.substring(0, cleanLabel.length.clamp(3, 44))
          : ((page?.host ?? '').replaceAll(RegExp(r'[^a-z0-9.]'), '').isEmpty
              ? candidate.kind.name
              : (page!.host).replaceAll(RegExp(r'[^a-z0-9.]'), ''));
      name = '${prefix}_${stamp.substring(stamp.length - 4)}.${_extensionFor(candidate.kind)}';
    }
    return name.replaceAll(RegExp(r'[/\\\x00-\x1f\x7f]'), '_');
  }

  static String _extensionFor(BrowserMediaKind kind) => switch (kind) {
    BrowserMediaKind.video => 'mp4',
    BrowserMediaKind.audio => 'm4a',
    BrowserMediaKind.image => 'jpg',
  };
}
