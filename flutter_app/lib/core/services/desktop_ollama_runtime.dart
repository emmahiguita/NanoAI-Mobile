import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Resuelve modelos instalados de Ollama y garantiza su API local en Windows.
class DesktopOllamaRuntime {
  DesktopOllamaRuntime._();
  static final DesktopOllamaRuntime instance = DesktopOllamaRuntime._();
  static const endpoint = 'http://127.0.0.1:11434/v1';
  Process? _server;

  /// Traduce la ruta de un manifiesto de Ollama a su nombre de etiqueta real.
  static String? modelNameForPath(String? rawPath) {
    if (rawPath == null) return null;
    final normalized = rawPath.replaceAll('\\', '/');
    final marker = normalized.toLowerCase().lastIndexOf('/manifests/');
    if (marker < 0) return null;
    var parts = normalized.substring(marker + 11).split('/');
    if (parts.length < 2) return null;
    if (parts.length >= 4 && parts[0] == 'registry.ollama.ai') {
      parts = parts.sublist(parts[1] == 'library' ? 2 : 1);
    }
    if (parts.length < 2) return null;
    final tag = parts.removeLast();
    return '${parts.join('/')}:$tag';
  }

  /// Confirma que el servicio local anuncia [model] y lo inicia si falta.
  Future<String> ensureModel(String rawPath) async {
    final model = modelNameForPath(rawPath);
    if (model == null) {
      throw StateError('La ruta no es un manifiesto de Ollama.');
    }
    if (!await _hasModel(model)) {
      if (await _isOnline()) {
        throw StateError('El servicio Ollama no anuncia el modelo "$model".');
      }
      await _startServer();
    }
    for (var attempt = 0; attempt < 60; attempt++) {
      if (await _hasModel(model)) {
        return model;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw StateError('Ollama no anuncia el modelo instalado "$model".');
  }

  /// Inicia `ollama serve` una sola vez y drena sus pipes para que no se bloquee.
  Future<void> _startServer() async {
    if (_server != null) {
      return;
    }
    if (!Platform.isWindows) {
      throw StateError(
        'El runtime de Ollama de escritorio solo se activa en Windows.',
      );
    }
    final executable = _findExecutable();
    if (executable == null) {
      throw StateError('No se encontró ollama.exe en PATH ni en AppData.');
    }
    final process = await Process.start(executable, const ['serve']);
    _server = process;
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    unawaited(
      process.exitCode.then((_) {
        if (_server?.pid == process.pid) _server = null;
      }),
    );
  }

  /// Busca el binario empaquetado por Ollama o instalado en la ruta de usuario.
  String? _findExecutable() {
    final local = Platform.environment['LOCALAPPDATA'];
    final candidates = <String>[
      if (local != null) '$local\\Programs\\Ollama\\ollama.exe',
      ...?(Platform.environment['PATH']
          ?.split(';')
          .map((p) => '$p\\ollama.exe')),
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  /// Consulta `/api/tags`; los modelos solo quedan activos si aparecen registrados.
  Future<bool> _hasModel(String expected) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final request = await client.getUrl(
        Uri.parse('http://127.0.0.1:11434/api/tags'),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 3),
      );
      if (response.statusCode != HttpStatus.ok) return false;
      final decoded = jsonDecode(await response.transform(utf8.decoder).join());
      final models =
          (decoded as Map<String, dynamic>)['models'] as List? ?? const [];
      return models.any(
        (item) =>
            item is Map &&
            item['name'].toString().toLowerCase() == expected.toLowerCase(),
      );
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Diferencia un servicio Ollama activo de un puerto local que no responde.
  Future<bool> _isOnline() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final request = await client.getUrl(
        Uri.parse('http://127.0.0.1:11434/api/version'),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 3),
      );
      await response.drain<void>();
      return response.statusCode == HttpStatus.ok;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
