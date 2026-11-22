// api_provider_vision_payload.dart — Serializador multimodal real para APIs Cloud.
//
// QUÉ HACE:
// Lee archivos de imagen locales adjuntos en el chat y construye los payloads
// multimodales nativos para Gemini (`inlineData`), OpenAI Responses (`input_image`),
// Anthropic (`image` base64) y OpenAI Chat Completions (`image_url`).
//
// CÓMO FUNCIONA:
// Carga hasta 4 imágenes reales de disco (máx. 12 MB cada una), deduce su MIME
// (`image/jpeg`, `image/png`, `image/webp`) y las codifica en Base64 sin bloquear UI.
//
// POR QUÉ:
// Elimina la brecha donde los modelos en la nube solo recibían texto OCR de ML Kit
// en lugar de ver directamente la fotografía o captura real (< 200 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

class EncodedVisionImage {
  const EncodedVisionImage({required this.mimeType, required this.base64Data});

  final String mimeType;
  final String base64Data;
}

abstract final class ApiProviderVisionPayload {
  static const int _maxBytes = 12 * 1024 * 1024;
  static const int _maxImages = 4;

  /// Lee y codifica imágenes locales existentes en Base64.
  static Future<List<EncodedVisionImage>> encodeFiles(List<String> paths) async {
    final encoded = <EncodedVisionImage>[];
    for (final raw in paths) {
      if (encoded.length >= _maxImages) break;
      final path = raw.trim();
      if (path.isEmpty) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      final len = await file.length();
      if (len <= 0 || len > _maxBytes) continue;
      final bytes = await file.readAsBytes();
      encoded.add(
        EncodedVisionImage(
          mimeType: _inferMime(path),
          base64Data: base64Encode(bytes),
        ),
      );
    }
    return encoded;
  }

  static String _inferMime(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }
}
