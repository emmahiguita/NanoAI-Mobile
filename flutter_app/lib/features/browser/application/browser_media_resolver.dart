// browser_media_resolver.dart — Reutiliza el resolver nativo de Búho AI desde el navegador.
//
// QUÉ HACE:
// Invoca `resolveMedia` del canal `dev.nanoai/floating` (yt-dlp → API social → sniffer) con la
// URL de la página activa y devuelve variantes Video/Audio/Foto ya resueltas.
//
// CÓMO FUNCIONA:
// Mapea `formats` o `downloadUrl` del resultado nativo al modelo `BrowserMediaCandidate`, sin
// descargar nada aquí; la descarga sigue por `BrowserDownloadPrompt` con firewall y verificación.
//
// POR QUÉ EXISTE:
// Da al navegador el mismo alcance que Búho AI para páginas sin URL de media directa (< 199 líneas).

library;

import 'dart:async';

import 'package:flutter/services.dart';

import 'browser_media_capture.dart';

/// Puente ligero al resolver multimedia nativo compartido con Búho AI.
abstract final class BrowserMediaResolver {
  const BrowserMediaResolver._();

  static const MethodChannel _channel = MethodChannel('dev.nanoai/floating');

  /// Resuelve la página en variantes descargables; vacío si no hay nada o el canal no responde.
  static Future<List<BrowserMediaCandidate>> resolve(
    Uri page, {
    bool audioOnly = false,
  }) async {
    if (page.scheme != 'http' && page.scheme != 'https') return const [];
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('resolveMedia', {
            'url': page.toString(),
            'audioOnly': audioOnly,
          })
          .timeout(const Duration(seconds: 16));
      if (raw?['ok'] != true) return const [];
      final results = <BrowserMediaCandidate>[];
      final formats = raw?['formats'];
      if (formats is List) {
        for (final entry in formats.whereType<Map>()) {
          final url = entry['url']?.toString() ?? '';
          if (url.isEmpty) continue;
          final kind = switch (entry['kind']?.toString()) {
            'audio' => BrowserMediaKind.audio,
            'image' => BrowserMediaKind.image,
            _ => BrowserMediaKind.video,
          };
          final title = (entry['title'] ?? '').toString().trim();
          final quality = (entry['quality'] ?? '').toString().trim();
          final label = [title, quality]
              .where((part) => part.isNotEmpty)
              .join(' · ');
          results.add(
            BrowserMediaCandidate(
              url: url,
              kind: kind,
              label: label.isEmpty ? null : label,
            ),
          );
        }
      }
      final direct = raw?['downloadUrl']?.toString() ?? '';
      if (results.isEmpty && direct.isNotEmpty) {
        final filename = raw?['filename']?.toString().trim() ?? '';
        results.add(
          BrowserMediaCandidate(
            url: direct,
            kind: audioOnly ? BrowserMediaKind.audio : BrowserMediaKind.video,
            label: filename.isEmpty ? null : filename,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }
}
