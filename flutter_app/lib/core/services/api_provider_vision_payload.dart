// api_provider_vision_payload.dart — Serializador multimodal real para proveedores REST.
//
// QUÉ HACE:
// Lee archivos de imagen reales desde disco, detecta su tipo MIME por cabecera mágica
// o extensión, los codifica en Base64 acotado (<= 8 MB) y construye los bloques de
// contenido multimodal para OpenAI Responses, Anthropic Messages, Gemini y OpenAI-Compat.
//
// CÓMO FUNCIONA:
// [ApiVisionPayloadBuilder.fromMediaPaths] filtra rutas válidas y genera instancias
// inmutables [ApiVisionImageInput]; cada adaptador invoca su formateador específico.
//
// POR QUÉ:
// Habilita visión real (píxeles reales, no solo texto ML Kit) en proveedores remotos
// manteniendo `api_provider_adapters.dart` por debajo de 200 líneas (SRP).
library;

import 'dart:convert';
import 'dart:io';

class ApiVisionImageInput {
  const ApiVisionImageInput({
    required this.bytesBase64,
    required this.mimeType,
    this.label = '',
  });

  final String bytesBase64;
  final String mimeType;
  final String label;

  String get dataUrl => 'data:$mimeType;base64,$bytesBase64';
}

abstract final class ApiVisionPayloadBuilder {
  static const int maxImageBytes = 8 * 1024 * 1024;

  /// Carga imágenes reales desde [paths] y devuelve entradas Base64 listas para REST.
  static Future<List<ApiVisionImageInput>> fromMediaPaths(
    List<String> paths, {
    int maxImages = 4,
  }) async {
    final out = <ApiVisionImageInput>[];
    for (final rawPath in paths) {
      if (out.length >= maxImages) break;
      final path = rawPath.trim();
      if (path.isEmpty) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      final len = await file.length();
      if (len <= 0 || len > maxImageBytes) continue;
      final bytes = await file.readAsBytes();
      out.add(
        ApiVisionImageInput(
          bytesBase64: base64Encode(bytes),
          mimeType: _detectMimeType(path, bytes),
          label: file.uri.pathSegments.isNotEmpty ? file.uri.pathSegments.last : '',
        ),
      );
    }
    return out;
  }

  /// Bloque de contenido para OpenAI Responses API (`input_text` + `input_image`).
  static dynamic openAiUserContent(String prompt, List<ApiVisionImageInput> images) {
    if (images.isEmpty) return prompt;
    return [
      {'type': 'input_text', 'text': prompt},
      for (final img in images) {'type': 'input_image', 'image_url': img.dataUrl},
    ];
  }

  /// Bloque de contenido para Anthropic Messages API (`image` base64 + `text`).
  static dynamic anthropicUserContent(String prompt, List<ApiVisionImageInput> images) {
    if (images.isEmpty) return prompt;
    return [
      for (final img in images)
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': img.mimeType,
            'data': img.bytesBase64,
          },
        },
      {'type': 'text', 'text': prompt},
    ];
  }

  /// Partes para Google Gemini (`inlineData` + `text`).
  static List<Map<String, dynamic>> geminiUserParts(
    String prompt,
    List<ApiVisionImageInput> images,
  ) {
    return [
      {'text': prompt},
      for (final img in images)
        {
          'inlineData': {'mimeType': img.mimeType, 'data': img.bytesBase64},
        },
    ];
  }

  /// Bloque de contenido para Chat Completions OpenAI-compatible (`image_url` + `text`).
  static dynamic openAiCompatibleUserContent(
    String prompt,
    List<ApiVisionImageInput> images,
  ) {
    if (images.isEmpty) return prompt;
    return [
      {'type': 'text', 'text': prompt},
      for (final img in images)
        {
          'type': 'image_url',
          'image_url': {'url': img.dataUrl},
        },
    ];
  }

  static String _detectMimeType(String path, List<int> bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45) {
      return 'image/webp';
    }
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
