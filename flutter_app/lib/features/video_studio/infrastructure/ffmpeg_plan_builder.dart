// ffmpeg_plan_builder.dart — Construye argumentos FFmpeg allowlisted y auditables.
//
// QUÉ HACE: Traduce un [VideoEditRequest] validado a una lista de argumentos
// y a la ruta de salida, sin usar shell.
// CÓMO FUNCIONA: Cada preset tiene su plantilla fija; los únicos valores
// variables son rutas y tiempos ya validados.
// POR QUÉ EXISTE: Impide que una instrucción de lenguaje natural o un usuario
// inyecten opciones arbitrarias de FFmpeg en el equipo.

import 'dart:io';

import '../domain/video_edit_plan.dart';
import 'video_probe.dart';

/// Comando listo para ejecutar y archivo que debe producir.
class FfmpegPlan {
  const FfmpegPlan({
    required this.arguments,
    required this.output,
    required this.label,
  });

  final List<String> arguments;
  final File output;
  final String label;
}

/// Constructor puro de comandos por preset.
abstract final class FfmpegPlanBuilder {
  static FfmpegPlan build({
    required File input,
    required VideoInfo info,
    required VideoEditRequest request,
    required Directory outputDir,
  }) {
    final extension = switch (request.preset) {
      VideoEditPreset.audio => 'mp3',
      VideoEditPreset.gif => 'gif',
      VideoEditPreset.thumbnail => 'png',
      _ => 'mp4',
    };
    final output = File(
      '${outputDir.path}${Platform.pathSeparator}'
      '${_baseName(input)}_${request.preset.name}_'
      '${DateTime.now().millisecondsSinceEpoch}.$extension',
    );
    final args = <String>[
      '-hide_banner',
      '-nostdin',
      '-y',
      '-progress', 'pipe:1',
    ];
    switch (request.preset) {
      case VideoEditPreset.trim:
        final from = request.start ?? Duration.zero;
        final to = request.end ?? info.duration;
        args.addAll([
          '-ss', _seconds(from),
          '-t', _seconds(to - from),
          '-i', input.path,
          '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20',
          '-c:a', 'aac', '-b:a', '160k',
          '-movflags', '+faststart',
          output.path,
        ]);
      case VideoEditPreset.vertical:
        args.addAll([
          '-i', input.path,
          '-vf',
          'scale=1080:1920:force_original_aspect_ratio=decrease,'
              'pad=1080:1920:(ow-iw)/2:(oh-ih)/2:color=black',
          '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '21',
          ..._audioArgs(info, bitrate: '160k'),
          '-movflags', '+faststart',
          output.path,
        ]);
      case VideoEditPreset.compress:
        args.addAll([
          '-i', input.path,
          '-vf', 'scale=1280:-2:force_original_aspect_ratio=decrease',
          '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '28',
          ..._audioArgs(info, bitrate: '128k'),
          '-movflags', '+faststart',
          output.path,
        ]);
      case VideoEditPreset.audio:
        args.addAll([
          '-i', input.path,
          '-vn',
          '-c:a', 'libmp3lame', '-q:a', '2',
          output.path,
        ]);
      case VideoEditPreset.gif:
        args.addAll([
          '-i', input.path,
          '-an',
          '-vf', 'fps=12,scale=640:-1:flags=lanczos',
          '-loop', '0',
          output.path,
        ]);
      case VideoEditPreset.thumbnail:
        args.addAll([
          '-i', input.path,
          '-an',
          '-vf', 'thumbnail,scale=1280:-2',
          '-frames:v', '1',
          output.path,
        ]);
    }
    return FfmpegPlan(
      arguments: args,
      output: output,
      label: '${request.preset.label} · ${output.uri.pathSegments.last}',
    );
  }

  /// Audio AAC solo cuando el archivo lo tiene; si no, se elimina la pista.
  static List<String> _audioArgs(VideoInfo info, {required String bitrate}) =>
      info.hasAudio
      ? ['-c:a', 'aac', '-b:a', bitrate]
      : ['-an'];

  /// Duración con milisegundos, formato aceptado por FFmpeg.
  static String _seconds(Duration value) =>
      (value.inMilliseconds / 1000).toStringAsFixed(3);

  /// Nombre base sin extensión y sin caracteres inválidos de Windows.
  static String _baseName(File input) {
    final name = input.uri.pathSegments.isEmpty
        ? 'video'
        : input.uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final clean = stem.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return clean.isEmpty ? 'video' : clean;
  }
}
