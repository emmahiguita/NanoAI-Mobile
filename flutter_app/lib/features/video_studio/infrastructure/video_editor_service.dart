// video_editor_service.dart — Ejecuta FFmpeg como proceso controlado.
//
// QUÉ HACE: Lanza el comando allowlisted, informa progreso real y permite
// cancelar sin dejar procesos huérfanos.
// CÓMO FUNCIONA: `Process.start` sin shell, lectura de `-progress pipe:1`
// (`out_time_us`) y captura acotada de stderr para diagnóstico.
// POR QUÉ EXISTE: La edición debe ser observable y cancelable; nada se ejecuta
// dentro de la UI ni bloquea el isolate principal.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ffmpeg_plan_builder.dart';
import 'video_toolchain.dart';

/// Resultado inmutable de una edición.
class VideoEditResult {
  const VideoEditResult._({
    this.output,
    this.error,
    this.cancelled = false,
  });

  factory VideoEditResult.success(File output) =>
      VideoEditResult._(output: output);

  factory VideoEditResult.failure(String error) =>
      VideoEditResult._(error: error);

  factory VideoEditResult.cancelled() =>
      const VideoEditResult._(cancelled: true);

  final File? output;
  final String? error;
  final bool cancelled;

  bool get ok => output != null && error == null && !cancelled;
}

/// Servicio de ejecución con dueño único del proceso activo.
class VideoEditorService {
  Process? _active;
  bool _cancelRequested = false;

  bool get isRunning => _active != null;

  /// Ejecuta el plan; [total] calibra la barra de progreso.
  Future<VideoEditResult> run({
    required VideoToolchain tools,
    required FfmpegPlan plan,
    required Duration total,
    void Function(double fraction)? onProgress,
  }) async {
    if (_active != null) {
      return VideoEditResult.failure('Ya hay una edición en curso.');
    }
    _cancelRequested = false;
    try {
      final process = await Process.start(
        tools.ffmpeg,
        plan.arguments,
        runInShell: false,
      );
      _active = process;
      final errors = StringBuffer();
      final stderrSub = process.stderr.transform(utf8.decoder).listen((chunk) {
        if (errors.length < 6000) errors.write(chunk);
      });
      final stdoutSub = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final separator = line.indexOf('=');
            if (separator <= 0) return;
            final key = line.substring(0, separator);
            final value = line.substring(separator + 1).trim();
            if (key != 'out_time_us') return;
            final micros = int.tryParse(value);
            if (micros == null || total.inMicroseconds <= 0) return;
            onProgress?.call(
              (micros / total.inMicroseconds).clamp(0.0, 1.0).toDouble(),
            );
          });
      final code = await process.exitCode;
      await stdoutSub.cancel();
      await stderrSub.cancel();
      _active = null;
      if (_cancelRequested) return VideoEditResult.cancelled();
      if (code != 0) {
        return VideoEditResult.failure(
          'FFmpeg terminó con código $code. ${_tail(errors.toString())}',
        );
      }
      final exists = await plan.output.exists();
      final length = exists ? await plan.output.length() : 0;
      if (length == 0) {
        return VideoEditResult.failure('No se generó el archivo de salida.');
      }
      onProgress?.call(1);
      return VideoEditResult.success(plan.output);
    } on Object catch (error) {
      _active = null;
      if (_cancelRequested) return VideoEditResult.cancelled();
      return VideoEditResult.failure('No se pudo ejecutar FFmpeg: $error');
    }
  }

  /// Termina el proceso activo; FFmpeg borra su salida parcial al salir.
  void cancel() {
    if (_active == null) return;
    _cancelRequested = true;
    _active!.kill();
  }

  /// Última línea útil del error, acotada para no volcar stderr completo.
  String _tail(String raw) {
    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'Sin detalle del error.';
    return lines.length > 3
        ? lines.sublist(lines.length - 3).join(' · ')
        : lines.join(' · ');
  }
}
