import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/models/chat_models.dart';
import '../domain/chat_turn_route_result.dart';

/// QUÉ HACE:
/// Resuelve solicitudes de generación y búsqueda de imágenes en el Chat guardando
/// el archivo real en disco local para renderizarlo con `NanoChatImageCard`.
///
/// CÓMO FUNCIONA:
/// - Generación IA ("genera/crea/dibuja una imagen de..."): usa Pollinations.ai (HTTPS).
/// - Búsqueda de fotos ("muéstrame/busca una imagen/foto de..."): consulta Wikimedia
///   Commons y cae automáticamente a generación IA si no hay fotografía coincidente.
///
/// POR QUÉ EXISTE:
/// Completa las capacidades multimedia del chat sin requerir claves pagas ni simular imágenes.
class ChatImageFastPath {
  const ChatImageFastPath();

  static const _ua = 'NanoAI-Mobile/1.0 (https://nanoai.dev)';

  static final RegExp _generateRegex = RegExp(
    r'^(?:por\s+favor\s+)?(?:genera|crea|dibuja|ilustra|dise[ñn]a|haz|hazme|pinta|generate|create|draw)\s+'
    r'(?:una?\s+)?(?:imagen|foto|ilustraci[oó]n|dibujo|arte|picture|image|photo)?\s*'
    r'(?:de\s+|sobre\s+|con\s+|of\s+|about\s+)?(.+)$',
    caseSensitive: false,
  );

  static final RegExp _searchRegex = RegExp(
    r'^(?:por\s+favor\s+)?(?:mu[eé]strame|ens[eé][ñn]ame|busca|b[uú]scame|dame|ver|show\s+me|find)\s+'
    r'(?:una?\s+)?(?:imagen|foto|fotograf[ií]a|picture|image|photo)\s*'
    r'(?:de\s+|sobre\s+|del\s+|de\s+la\s+|of\s+)?(.+)$',
    caseSensitive: false,
  );

  /// Detecta si [text] pide generar o mostrar una imagen y devuelve `(isGenerate, prompt)`.
  static ({bool isGenerate, String prompt})? parseIntent(String text) {
    final clean = text.trim();
    final gen = _generateRegex.firstMatch(clean);
    if (gen != null) {
      final hasImageWord = RegExp(
        r'\b(?:imagen|foto|ilustraci[oó]n|dibujo|arte|dibuja|ilustra|pinta|image|photo|draw)\b',
        caseSensitive: false,
      ).hasMatch(clean);
      final subject = gen.group(1)?.trim() ?? '';
      if (hasImageWord && subject.length >= 2) {
        return (isGenerate: true, prompt: subject);
      }
    }
    final search = _searchRegex.firstMatch(clean);
    if (search != null) {
      final subject = search.group(1)?.trim() ?? '';
      if (subject.length >= 2) {
        return (isGenerate: false, prompt: subject);
      }
    }
    return null;
  }

  /// Ejecuta la obtención real de la imagen y devuelve un `ChatMessage` con `[NANO_IMAGE:...]`.
  Future<ChatTurnRouteResult?> tryRoute(String text) async {
    final intent = parseIntent(text);
    if (intent == null) return null;

    final subject = intent.prompt.replaceAll(RegExp(r'[?!.]+$'), '').trim();
    String? savedPath;
    var sourceLabel = 'Imagen generada con IA';

    if (!intent.isGenerate) {
      savedPath = await _fetchWikimediaPhoto(subject);
      if (savedPath != null) sourceLabel = 'Fotografía · Wikimedia Commons';
    }
    if (savedPath == null) {
      savedPath = await _generateAiImage(subject);
      sourceLabel = 'Imagen generada con IA';
    }
    if (savedPath == null && intent.isGenerate) {
      savedPath = await _fetchWikimediaPhoto(subject);
      if (savedPath != null) sourceLabel = 'Referencia visual · Wikimedia Commons';
    }

    if (savedPath == null) {
      return ChatTurnRouteResult.completed(
        ChatMessage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          sender: MessageSender.ai,
          text:
              'No pude descargar o generar la imagen para "$subject" en este momento. '
              'Verifica tu conexión a internet e inténtalo de nuevo.',
          timestamp: DateTime.now(),
          status: MessageStatus.sent,
          source: MessageSource.device,
        ),
      );
    }

    return ChatTurnRouteResult.completed(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        sender: MessageSender.ai,
        text: '$sourceLabel: **$subject**\n[NANO_IMAGE:$savedPath|$subject]',
        timestamp: DateTime.now(),
        status: MessageStatus.sent,
        source: MessageSource.device,
        suggestions: const ['Generar otra versión', 'Describir esta imagen'],
      ),
    );
  }

  Future<String?> _generateAiImage(String prompt) async {
    final encoded = Uri.encodeComponent(prompt);
    final seed = Random().nextInt(999999);
    final urls = [
      'https://image.pollinations.ai/prompt/$encoded?width=768&height=768&nologo=true&seed=$seed',
      'https://image.pollinations.ai/prompt/$encoded?width=512&height=512&nologo=true&model=turbo&seed=$seed',
    ];
    for (final raw in urls) {
      try {
        final res = await http
            .get(
              Uri.parse(raw),
              headers: const {
                'User-Agent': _ua,
                'Accept': 'image/jpeg,image/png,image/*,*/*;q=0.8',
              },
            )
            .timeout(const Duration(seconds: 28));
        final contentType = (res.headers['content-type'] ?? '').toLowerCase();
        if (res.statusCode == 200 &&
            res.bodyBytes.length >= 2048 &&
            contentType.startsWith('image/')) {
          final ext = contentType.contains('png') ? 'png' : 'jpg';
          return _saveBytes(res.bodyBytes, ext);
        }
      } catch (_) {}
    }
    return null;
  }

  Future<String?> _fetchWikimediaPhoto(String query) async {
    try {
      final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
        'action': 'query',
        'generator': 'search',
        'gsrnamespace': '6',
        'gsrsearch': query,
        'gsrlimit': '5',
        'prop': 'imageinfo',
        'iiprop': 'url|mime',
        'iiurlwidth': '800',
        'format': 'json',
      });
      final res = await http
          .get(uri, headers: const {'User-Agent': _ua})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final pages = (decoded['query'] as Map?)?['pages'] as Map?;
      if (pages == null) return null;
      for (final page in pages.values) {
        final infoList = (page as Map)['imageinfo'] as List?;
        if (infoList == null || infoList.isEmpty) continue;
        final info = infoList.first as Map;
        final mime = (info['mime'] ?? '').toString();
        if (!mime.startsWith('image/jpeg') && !mime.startsWith('image/png')) {
          continue;
        }
        final url = (info['thumburl'] ?? info['url'])?.toString();
        if (url == null || url.isEmpty) continue;
        final imgRes = await http
            .get(Uri.parse(url), headers: const {'User-Agent': _ua})
            .timeout(const Duration(seconds: 12));
        if (imgRes.statusCode == 200 && imgRes.bodyBytes.length >= 1024) {
          final ext = mime.contains('png') ? 'png' : 'jpg';
          return _saveBytes(imgRes.bodyBytes, ext);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String> _saveBytes(List<int> bytes, String ext) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/nano_chat_images');
    if (!await dir.exists()) await dir.create(recursive: true);
    final file = File(
      '${dir.path}/nano_img_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
