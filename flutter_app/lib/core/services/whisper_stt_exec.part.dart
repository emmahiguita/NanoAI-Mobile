part of 'whisper_stt_service.dart';

// whisper_stt_exec.part.dart — Resolución de binario whisper-cli (< 200 líneas, SRP).
extension _WhisperExecResolver on WhisperSttService {
  /// Resuelve la ruta del ejecutable `whisper.sh` / `whisper-cli` en el sandbox.
  Future<String?> _resolveWhisperExecutable() async {
    try {
      final models = await CatalogLocalModelRepository.modelsDir();
      if (models != null) {
        final nano = File(models).parent.path;
        final w = File('$nano/engine/whisper.sh');
        if (w.existsSync()) return w.path;
        final c = File('$nano/engine/whisper-cli');
        if (c.existsSync()) return c.path;
      }
    } catch (_) {}

    const candidates = [
      '/data/user/0/dev.nanoai.mobile/files/nano/engine/whisper.sh',
      '/data/data/dev.nanoai.mobile/files/nano/engine/whisper.sh',
      '/data/user/0/dev.nanoai.mobile/files/nano/engine/whisper-cli',
      '/data/data/dev.nanoai.mobile/files/nano/engine/whisper-cli',
      '/data/local/tmp/whisper.sh',
      '/data/local/tmp/whisper-cli',
      'whisper-cli',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
      try {
        final res = await Process.run('which', [c]);
        if (res.exitCode == 0 && (res.stdout as String).trim().isNotEmpty) {
          return c;
        }
      } catch (_) {}
    }
    return null;
  }
}
