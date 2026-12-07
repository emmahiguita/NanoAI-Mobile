// video_probe.dart — Inspección real de archivos de video con FFprobe.
//
// QUÉ HACE: Lee duración, resolución, codecs y presencia de audio.
// CÓMO FUNCIONA: Ejecuta `ffprobe -print_format json -show_format -show_streams`
// y parsea solo los campos necesarios.
// POR QUÉ EXISTE: El plan de edición y la barra de progreso necesitan datos
// verificados, no estimaciones de la extensión del archivo.

import 'dart:convert';
import 'dart:io';

import 'video_toolchain.dart';

/// Metadatos mínimos y verificados de un archivo de video.
class VideoInfo {
  const VideoInfo({
    required this.duration,
    required this.width,
    required this.height,
    required this.fps,
    required this.videoCodec,
    required this.audioCodec,
    required this.sizeBytes,
  });

  final Duration duration;
  final int width;
  final int height;
  final double fps;
  final String videoCodec;
  final String? audioCodec;
  final int sizeBytes;

  bool get hasAudio => audioCodec != null && audioCodec!.isNotEmpty;
  bool get hasVideo => width > 0 && height > 0;
}

/// Inspecciona archivos locales; cualquier fallo devuelve `null` sin excepción.
class VideoProbe {
  const VideoProbe();

  Future<VideoInfo?> inspect(File file, VideoToolchain tools) async {
    if (!await file.exists()) return null;
    final result = await Process.run(tools.ffprobe, [
      '-v', 'error',
      '-print_format', 'json',
      '-show_format',
      '-show_streams',
      file.path,
    ], runInShell: false);
    if (result.exitCode != 0) return null;
    final raw = result.stdout;
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final streams = (json['streams'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      final format = json['format'] as Map<String, dynamic>? ?? const {};
      final video = _firstOfType(streams, 'video');
      final audio = _firstOfType(streams, 'audio');
      final seconds = double.tryParse('${format['duration'] ?? ''}') ?? 0;
      return VideoInfo(
        duration: Duration(milliseconds: (seconds * 1000).round()),
        width: (video?['width'] as num?)?.toInt() ?? 0,
        height: (video?['height'] as num?)?.toInt() ?? 0,
        fps: _parseRate('${video?['avg_frame_rate'] ?? ''}'),
        videoCodec: '${video?['codec_name'] ?? 'desconocido'}',
        audioCodec: audio == null ? null : '${audio['codec_name'] ?? 'desconocido'}',
        sizeBytes: int.tryParse('${format['size'] ?? ''}') ?? await file.length(),
      );
    } on Object {
      return null;
    }
  }

  /// Primer stream del tipo pedido, sin depender de extensiones externas.
  Map<String, dynamic>? _firstOfType(
    List<Map<String, dynamic>> streams,
    String type,
  ) {
    for (final stream in streams) {
      if (stream['codec_type'] == type) return stream;
    }
    return null;
  }

  /// Convierte `30000/1001` a 29.97; tolera valores inválidos.
  double _parseRate(String raw) {
    final parts = raw.split('/');
    final numerator = double.tryParse(parts.first) ?? 0;
    final denominator = parts.length > 1 ? double.tryParse(parts[1]) ?? 0 : 1;
    if (denominator == 0) return numerator;
    return numerator / denominator;
  }
}
