// video_toolchain.dart — Localiza FFmpeg y FFprobe instalados en el equipo.
//
// QUÉ HACE: Resuelve las rutas absolutas de `ffmpeg` y `ffprobe` sin depender
// del shell ni de variables globales del proceso.
// CÓMO FUNCIONA: Recorre PATH y la carpeta de enlaces de WinGet en Windows.
// POR QUÉ EXISTE: El editor de escritorio es determinista y auditable; exigir
// el binario real evita prometer edición cuando la herramienta no está.

import 'dart:io';

/// Par de binarios verificados que usa el Estudio de Video.
class VideoToolchain {
  const VideoToolchain({required this.ffmpeg, required this.ffprobe});

  final String ffmpeg;
  final String ffprobe;

  /// Devuelve la cadena detectada o `null` si falta cualquiera de los dos.
  static VideoToolchain? detect() {
    final ffmpeg = _resolve('ffmpeg');
    final ffprobe = _resolve('ffprobe');
    if (ffmpeg == null || ffprobe == null) return null;
    return VideoToolchain(ffmpeg: ffmpeg, ffprobe: ffprobe);
  }

  /// Busca el ejecutable en PATH y en la carpeta de enlaces de WinGet.
  static String? _resolve(String baseName) {
    final candidates = <String>[
      if (Platform.isWindows) '$baseName.exe' else baseName,
    ];
    final separator = Platform.isWindows ? ';' : ':';
    final dirs = (Platform.environment['PATH'] ?? '')
        .split(separator)
        .where((dir) => dir.trim().isNotEmpty);
    final search = <String>[...dirs];
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (Platform.isWindows && localAppData != null) {
      search.add('$localAppData\\Microsoft\\WinGet\\Links');
    }
    for (final dir in search) {
      for (final name in candidates) {
        final file = File('$dir${Platform.pathSeparator}$name');
        if (file.existsSync()) return file.path;
      }
    }
    return null;
  }
}
