// desktop_litert_runner.dart — Ejecutor nativo LiteRT-LM para escritorio PC (< 135 líneas).
//
// QUÉ HACE:
// Permite cargar y ejecutar modelos `.litertlm` reales en Windows/Linux/macOS usando
// el CLI oficial de Google `litert-lm` (`litert-lm.exe`) instalado en el equipo.
//
// CÓMO FUNCIONA:
// - Localiza `litert-lm.exe` en `%USERPROFILE%\.local\bin`, junto a `nanoai.exe` o en `PATH`.
// - Valida que el archivo `.litertlm` exista en disco en `initialize()`.
// - En `streamPrompt()`, lanza `litert-lm run <modelPath> --prompt <prompt>` y emite
//   cada chunk real de `stdout` como `LLMStreamToken` con cancelación determinista (`kill`).
//
// POR QUÉ EXISTE:
// Hace que `gemma-4-E2B-it.litertlm` y cualquier modelo LiteRT-LM funcionen de verdad
// en NanoAI Escritorio sin depender de JNI Android.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'llm_engine_models.dart';

/// Ejecutor real de modelos `.litertlm` en escritorio mediante `litert-lm`.
class DesktopLiteRtRunner {
  Process? _activeProcess;
  String? _activeRequestId;

  /// Localiza el ejecutable `litert-lm` en rutas estándar de Windows/Linux/macOS o `PATH`.
  String? findExecutable() {
    final exeName = Platform.isWindows ? 'litert-lm.exe' : 'litert-lm';
    final home =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    final candidates = <String>[
      '$exeDir$sep$exeName',
      if (home.isNotEmpty) '$home$sep.local${sep}bin$sep$exeName',
      if (home.isNotEmpty) '$home${sep}AppData${sep}Local${sep}Programs${sep}NanoAI$sep$exeName',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    final pathEnv = Platform.environment['PATH'] ?? '';
    final splitter = Platform.isWindows ? ';' : ':';
    for (final dir in pathEnv.split(splitter)) {
      if (dir.trim().isEmpty) continue;
      final candidate = '${dir.trim()}$sep$exeName';
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  /// Verifica que exista `litert-lm` y el archivo `.litertlm`.
  bool canRunModel(String modelPath) =>
      findExecutable() != null && File(modelPath).existsSync();

  /// Cancela cualquier inferencia activa liberando el subproceso de inmediato.
  Future<bool> cancel(String? requestId) async {
    if (requestId != null && _activeRequestId != null && _activeRequestId != requestId) {
      return false;
    }
    final proc = _activeProcess;
    _activeProcess = null;
    _activeRequestId = null;
    if (proc != null) {
      try {
        proc.kill();
      } catch (_) {}
      return true;
    }
    return false;
  }

  /// Ejecuta `litert-lm run <modelPath> --prompt <prompt>` emitiendo tokens en tiempo real.
  Stream<LLMStreamToken> streamPrompt({
    required String modelPath,
    required String prompt,
    required String requestId,
    String? context,
    List<Map<String, String>>? history,
  }) async* {
    final exe = findExecutable();
    if (exe == null) {
      throw LLMEngineException(
        'No se encontró litert-lm en el PC. Instálalo con: uv tool install litert-lm',
      );
    }
    if (!File(modelPath).existsSync()) {
      throw LLMEngineException('Modelo LiteRT-LM no encontrado: $modelPath');
    }

    final fullPrompt = _composePrompt(prompt: prompt, context: context, history: history);
    final proc = await Process.start(
      exe,
      <String>['run', modelPath, '--prompt', fullPrompt],
      runInShell: false,
    );
    _activeProcess = proc;
    _activeRequestId = requestId;
    final stderrBuf = StringBuffer();
    final stderrSub = proc.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderrBuf.write);

    try {
      await for (final chunk in proc.stdout.transform(const Utf8Decoder(allowMalformed: true))) {
        if (chunk.isNotEmpty) {
          yield LLMStreamToken(content: chunk, stop: false);
        }
      }
      final exitCode = await proc.exitCode;
      if (exitCode != 0 && _activeRequestId == requestId) {
        final err = stderrBuf.toString().trim();
        throw LLMEngineException(
          err.isNotEmpty ? 'LiteRT-LM falló: $err' : 'LiteRT-LM terminó con código $exitCode',
        );
      }
      yield const LLMStreamToken(content: '', stop: true);
    } finally {
      await stderrSub.cancel();
      if (_activeProcess?.pid == proc.pid) {
        _activeProcess = null;
        _activeRequestId = null;
      }
    }
  }

  String _composePrompt({
    required String prompt,
    String? context,
    List<Map<String, String>>? history,
  }) {
    final buf = StringBuffer();
    if (context != null && context.trim().isNotEmpty) {
      buf.writeln(context.trim());
      buf.writeln();
    }
    if (history != null && history.isNotEmpty) {
      for (final m in history) {
        final role = m['role'] ?? 'user';
        final text = m['content'] ?? '';
        if (text.trim().isNotEmpty) buf.writeln('$role: $text');
      }
      buf.writeln();
    }
    buf.write(prompt);
    return buf.toString();
  }
}
