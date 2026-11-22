import 'dart:io';

import 'package:nanoai/core/services/rootfs_manager.dart';
import 'package:nanoai/core/services/shell_executor.dart';
import 'package:nanoai/features/terminal/agy_session_helper.dart';

/// Descubre modelos disponibles en Antigravity CLI (`agy models`) sin abrir PTY.
abstract final class AgyModelsDiscovery {
  /// Ejecuta `agy models` en el rootfs cuando el binario existe y devuelve
  /// pares `(id, label)` verificados. Si no hay sesión o falla, retorna vacío.
  static Future<List<({String id, String label})>> listAvailableModels() async {
    const universalFallback = <({String id, String label})>[
      (id: 'nano-agy-bridge', label: 'Antigravity CLI Bridge (127.0.0.1:7788/v1)'),
    ];
    if (!Platform.isAndroid) return universalFallback;
    final rootfs = RootfsManager.instance;
    final usrDir = rootfs.usrDir ?? '/data/user/0/dev.nanoai.mobile/files/nano/usr';
    if (!File('$usrDir/bin/agy').existsSync()) return universalFallback;

    final baseDir = Directory(usrDir).parent.path;
    final homeDir = AgySessionHelper.resolveHomeDir(baseDir);
    try {
      final shell = ShellExecutor(rootfs: rootfs);
      if (!shell.initialized) await shell.init();
      final res = await shell.execRootfs(
        '$usrDir/bin/agy',
        const ['models'],
        env: {'HOME': homeDir},
        timeout: const Duration(seconds: 4),
      );
      if (res.exitCode != 0 || res.stdout.trim().isEmpty) return const [];
      return parseOutput(res.stdout);
    } catch (_) {
      return const [];
    }
  }

  /// Extrae IDs y etiquetas limpias de la salida tabular o en lista de `agy models`.
  static List<({String id, String label})> parseOutput(String raw) {
    final found = <({String id, String label})>[];
    final seen = <String>{};
    for (final rawLine in raw.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('ERROR:') ||
          line.startsWith('Error:') ||
          line.startsWith('Fetching ') ||
          line.startsWith('Available ') ||
          RegExp(r'^[IWEF]\d{4}\s').hasMatch(line) ||
          RegExp(r'^[-=─]+$').hasMatch(line)) {
        continue;
      }
      line = line.replaceFirst(RegExp(r'^[-*•]\s*'), '').trim();
      if (line.isEmpty) continue;
      final lower = line.toLowerCase();
      if (lower == 'id' || lower.startsWith('model ') || lower.startsWith('name ')) {
        continue;
      }
      final parts = line.split(RegExp(r'\s{2,}|\t'));
      final id = parts.first.split(' ').first.replaceAll(RegExp(r'[*`]+'), '').trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final label = parts.length > 1 && parts[1].trim().isNotEmpty
          ? '${parts[1].trim()} ($id)'
          : id;
      found.add((id: id, label: label));
    }
    return found;
  }
}
