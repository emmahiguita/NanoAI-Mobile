import '../../engine/messaging/conversation_memory.dart';
import '../widgets/parsed_media_message.dart';

/// Distingue el registro antiguo de apertura de un adjunto despachado.
abstract final class LocalAttachmentHistory {
  static final _privatePath = RegExp(
    r'^/data/(?:user/\d+|data)/dev[.]nanoai[.]mobile(?:[.]validation)?/(?:files|cache)/',
  );

  /// Las versiones anteriores escrib?an la ruta al abrir WhatsApp, sin observar Enviar.
  static bool isLegacyOpening(ConversationMemoryEntry entry) =>
      entry.kind == ConversationMemoryEntryKind.outboundDispatched &&
      hasLegacyPath(entry.text);

  /// Detecta el formato anterior, con una ruta privada en su propia l?nea.
  static bool hasLegacyPath(String body) =>
      body.split('\n').any((line) => _privatePath.hasMatch(line.trim()));

  /// Guarda una etiqueta multimedia reconocida por la burbuja, con el pie intacto.
  static String dispatchedBody(String path, String caption) {
    if (path.isEmpty) return caption;
    final parsed = ParsedMediaMessage.parse(path);
    final tag = parsed.images.isNotEmpty
        ? 'Imagen'
        : parsed.videos.isNotEmpty
        ? 'Video'
        : parsed.audios.isNotEmpty
        ? 'Audio'
        : parsed.pdfs.isNotEmpty
        ? 'PDF'
        : 'Archivo';
    return [if (caption.isNotEmpty) caption, '[$tag: $path]'].join('\n');
  }

  /// Evita mostrar rutas de almacenamiento en el resumen de conversaciones.
  static String preview(String body) {
    final local = body.split('\n').where((line) {
      final value = line.trim();
      return _privatePath.hasMatch(value) ||
          (value.startsWith('[') &&
              value.endsWith(']') &&
              value.contains(': /') &&
              _privatePath.hasMatch(value.split(': ').skip(1).join(': ')));
    }).toList();
    if (local.isEmpty) return body;
    final parsed = ParsedMediaMessage.parse(body);
    if (parsed.images.isNotEmpty) return 'Foto';
    if (parsed.videos.isNotEmpty) return 'Video';
    if (parsed.audios.isNotEmpty) return 'Audio';
    if (parsed.pdfs.isNotEmpty) return 'Documento PDF';
    return 'Archivo adjunto';
  }
}
