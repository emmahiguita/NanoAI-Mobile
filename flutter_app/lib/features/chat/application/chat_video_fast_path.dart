// chat_video_fast_path.dart — Edición de video por prompt desde el chat del búho.
//
// QUÉ HACE: Detecta órdenes explícitas (`@video …`) o frases claras como
// «recorta el video …» y ejecuta un preset local allowlisted con FFmpeg.
// CÓMO FUNCIONA: Extrae preset, ruta y tiempos del texto; si no hay ruta usa el
// último video adjunto al chat; devuelve el resultado como mensaje del búho.
// POR QUÉ EXISTE: El usuario no debería abrir otra pantalla para editar por
// prompt, y ninguna frase libre se convierte en argumentos arbitrarios.

import 'dart:io';

import '../../../core/media/media_library.dart';
import '../../../core/models/chat_models.dart';
import '../../video_studio/application/video_output_directory.dart';
import '../../video_studio/domain/video_edit_plan.dart';
import '../../video_studio/infrastructure/ffmpeg_plan_builder.dart';
import '../../video_studio/infrastructure/video_editor_service.dart';
import '../../video_studio/infrastructure/video_probe.dart';
import '../../video_studio/infrastructure/video_toolchain.dart';
import '../domain/chat_turn_route_result.dart';

/// Enrutador determinista de edición de video (solo escritorio).
class ChatVideoFastPath {
  const ChatVideoFastPath();

  static final _service = VideoEditorService();
  static final _explicit = RegExp(r'^\s*@video\b', caseSensitive: false);
  static final _verb = RegExp(
    r'\b(edita|editar|recorta|recortar|corta|cortar|comprime|comprimir|'
    r'reduce|reducir|convierte|convertir|extrae|extraer|haz|hacer|genera|generar)\b',
    caseSensitive: false,
  );
  static final _noun = RegExp(
    r'\b(video|clip|grabaci[oó]n|reel)\b',
    caseSensitive: false,
  );
  static final _followUp = RegExp(
    r'\b(hazlo|ponlo|convi[eé]rtelo|s[aá]calo)\b.*'
    r'\b(vertical|gif|audio|miniatura|comprim\w*|recort\w*)',
    caseSensitive: false,
  );

  /// Indica si el turno pertenece a este enrutador (evita bloquear el adjunto).
  static bool looksLikeVideoEdit(String text) {
    final trimmed = text.trim();
    if (_explicit.hasMatch(trimmed)) return true;
    if (_followUp.hasMatch(trimmed)) return true;
    return _noun.hasMatch(trimmed) && _verb.hasMatch(trimmed);
  }

  /// Ejecuta la orden si aplica; `null` deja el turno al resto del chat.
  Future<ChatTurnRouteResult?> tryRoute({
    required String text,
    String? lastVideoPath,
  }) async {
    if (!looksLikeVideoEdit(text) || !_isDesktop) return null;
    final tools = VideoToolchain.detect();
    if (tools == null) {
      return _reply(
        'No encuentro FFmpeg en este PC. Instálalo con '
        '`winget install Gyan.FFmpeg` y vuelve a pedirlo.',
      );
    }
    var path = _extractPath(text) ?? lastVideoPath;
    path ??= (await MediaLibrary.instance.latest(MediaAssetKind.video))?.path;
    if (path == null || !await File(path).exists()) {
      return _reply(
        'Necesito un video real. Adjúntalo al chat o escribe su ruta entre '
        'comillas, por ejemplo: @video vertical "C:\\videos\\clip.mp4".',
      );
    }
    final lower = text.toLowerCase();
    final request = VideoEditRequest(
      preset: _preset(lower),
      start: _startTime(lower),
      end: _endTime(lower),
    );
    final info = await const VideoProbe().inspect(File(path), tools);
    if (info == null || !info.hasVideo) {
      return _reply('No pude leer ese video con FFprobe. Verifica la ruta.');
    }
    final invalid = request.validate(info.duration);
    if (invalid != null) return _reply(invalid);
    final plan = FfmpegPlanBuilder.build(
      input: File(path),
      info: info,
      request: request,
      outputDir: await resolveVideoOutputDirectory(),
    );
    final result = await _service.run(
      tools: tools,
      plan: plan,
      total: info.duration,
    );
    if (result.cancelled) return _reply('Edición cancelada.');
    if (!result.ok) {
      return _reply('No pude editar el video: ${result.error}');
    }
    await MediaLibrary.instance.record(
      kind: request.preset.assetKind,
      path: result.output!.path,
      provider: 'ffmpeg',
      prompt: text,
    );
    return _reply(
      'Listo. ${request.preset.label} terminado en tu PC.\n'
      '${result.output!.path}',
    );
  }

  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// Primer preset reconocido; sin pistas cae en comprimir (acción segura).
  VideoEditPreset _preset(String lower) {
    if (RegExp(r'vertical|9[:x]16|reel|tiktok|historia').hasMatch(lower)) {
      return VideoEditPreset.vertical;
    }
    if (RegExp(r'\bgif\b').hasMatch(lower)) return VideoEditPreset.gif;
    if (RegExp(r'miniatura|portada|thumbnail').hasMatch(lower)) {
      return VideoEditPreset.thumbnail;
    }
    if (RegExp(r'audio|mp3|m[uú]sica').hasMatch(lower)) {
      return VideoEditPreset.audio;
    }
    if (RegExp(r'recorta|recortar|corta|cortar|segmento|desde|hasta')
        .hasMatch(lower)) {
      return VideoEditPreset.trim;
    }
    return VideoEditPreset.compress;
  }

  /// Ruta entre comillas o token con extensión de video aceptada.
  String? _extractPath(String text) {
    const extensions = r'(?:mp4|mov|mkv|webm|avi|m4v)';
    final quoted = RegExp(
      '"([^"]+\\.$extensions)"|\'([^\']+\\.$extensions)\'',
      caseSensitive: false,
    ).firstMatch(text);
    if (quoted != null) {
      return (quoted.group(1) ?? quoted.group(2))?.trim();
    }
    final bare = RegExp(
      '(?:[A-Za-z]:[\\\\/][^\\s"\'<>|]+\\.$extensions)'
      '|(?:[^\\s"\'<>|]+\\.$extensions)',
      caseSensitive: false,
    ).firstMatch(text);
    return bare?.group(0)?.replaceAll(RegExp(r'[.,;]+$'), '');
  }

  /// Tiempos `mm:ss`, `hh:mm:ss` o `12s`, en orden de aparición.
  List<Duration> _times(String text) {
    final values = <Duration>[];
    for (final match in RegExp(r'\b(?:(\d{1,2}):)?(\d{1,2}):(\d{2})\b')
        .allMatches(text)) {
      final hours = int.tryParse(match.group(1) ?? '') ?? 0;
      final minutes = int.tryParse(match.group(2) ?? '') ?? 0;
      final seconds = int.tryParse(match.group(3) ?? '') ?? 0;
      values.add(Duration(hours: hours, minutes: minutes, seconds: seconds));
    }
    for (final match in RegExp(r'\b(\d+(?:[.,]\d+)?)\s*(?:s|seg|segundos?)\b')
        .allMatches(text)) {
      final seconds =
          double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0;
      values.add(Duration(milliseconds: (seconds * 1000).round()));
    }
    return values;
  }

  Duration? _startTime(String text) {
    final values = _times(text);
    if (values.length >= 2) return values.first;
    if (values.length == 1 && RegExp(r'desde|a partir de').hasMatch(text)) {
      return values.first;
    }
    return null;
  }

  Duration? _endTime(String text) {
    final values = _times(text);
    if (values.length >= 2) return values[1];
    if (values.length == 1 && !RegExp(r'desde|a partir de').hasMatch(text)) {
      return values.first;
    }
    return null;
  }

  /// Respuesta del búho sin pasar por el modelo generativo.
  ChatTurnRouteResult _reply(String text) {
    final now = DateTime.now();
    return ChatTurnRouteResult.completed(ChatMessage(
      id: now.microsecondsSinceEpoch.toString(),
      sender: MessageSender.ai, text: text, timestamp: now));
  }
}
