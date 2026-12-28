// local_cli_registry.dart — Descubrimiento y ejecución de CLIs de IA instalados en el equipo.
//
// QUÉ HACE:
// Detecta automáticamente CLIs externos (`opencode`, `codex`, `claude`, `gemini`,
// `aider`, `goose`, `qwen`) en PATH y rutas estándar de npm/cargo/bun/WinGet.
//
// CÓMO FUNCIONA:
// - Consulta `where.exe` (Windows) o `command -v` (POSIX) y verifica rutas de usuario
//   comunes (`%APPDATA%\npm`, `~/.cargo/bin`, `~/.local/bin`, `~/.bun/bin`).
// - Expone el mapa de entorno `OPENAI_BASE_URL=http://127.0.0.1:<port>/v1` para que
//   cualquier CLI compatible pueda usar `nanortime.exe --server` como backend local.
//
// POR QUÉ EXISTE:
// Permite a Nano Desktop y al puente `/agy/clis` reconocer los CLIs instalados en el PC.
library;

import 'dart:io';

import 'terminal_types.dart';

/// Descriptor inmutable de un CLI de IA reconocido por Nano Desktop.
final class LocalCliSpec {
  const LocalCliSpec({
    required this.id,
    required this.label,
    required this.binaries,
    required this.supportsLocalOpenAi,
  });

  final String id;
  final String label;
  final List<String> binaries;
  final bool supportsLocalOpenAi;
}

/// Resultado real de detección en disco/PATH para un [LocalCliSpec].
final class DetectedLocalCli {
  const DetectedLocalCli({
    required this.spec,
    required this.executablePath,
  });

  final LocalCliSpec spec;
  final String? executablePath;

  bool get installed => executablePath != null && executablePath!.isNotEmpty;

  Map<String, Object?> toJson({int nanortimePort = 8080}) => <String, Object?>{
    'id': spec.id,
    'label': spec.label,
    'installed': installed,
    'path': executablePath,
    'supportsLocalOpenAi': spec.supportsLocalOpenAi,
    if (spec.supportsLocalOpenAi)
      'openAiBaseUrl': 'http://127.0.0.1:$nanortimePort/v1',
  };
}

/// Catálogo y detector de CLIs externos compatibles con Nano Desktop.
abstract final class LocalCliRegistry {
  static const List<LocalCliSpec> catalog = <LocalCliSpec>[
    LocalCliSpec(
      id: 'opencode',
      label: 'OpenCode CLI',
      binaries: <String>['opencode.exe', 'opencode.cmd', 'opencode'],
      supportsLocalOpenAi: true,
    ),
    LocalCliSpec(
      id: 'codex',
      label: 'OpenAI Codex CLI',
      binaries: <String>['codex.cmd', 'codex.exe', 'codex'],
      supportsLocalOpenAi: true,
    ),
    LocalCliSpec(
      id: 'claude',
      label: 'Claude Code CLI',
      binaries: <String>['claude.cmd', 'claude.exe', 'claude'],
      supportsLocalOpenAi: false,
    ),
    LocalCliSpec(
      id: 'gemini',
      label: 'Gemini CLI',
      binaries: <String>['gemini.cmd', 'gemini.exe', 'gemini'],
      supportsLocalOpenAi: false,
    ),
    LocalCliSpec(
      id: 'aider',
      label: 'Aider CLI',
      binaries: <String>['aider.exe', 'aider.cmd', 'aider'],
      supportsLocalOpenAi: true,
    ),
    LocalCliSpec(
      id: 'goose',
      label: 'Goose CLI',
      binaries: <String>['goose.exe', 'goose.cmd', 'goose'],
      supportsLocalOpenAi: true,
    ),
    LocalCliSpec(
      id: 'qwen',
      label: 'Qwen Code CLI',
      binaries: <String>['qwen.cmd', 'qwen.exe', 'qwen'],
      supportsLocalOpenAi: true,
    ),
  ];

  /// Devuelve todos los CLIs del catálogo con su estado real en este sistema.
  static List<DetectedLocalCli> discoverAll() => catalog
      .map((spec) => DetectedLocalCli(spec: spec, executablePath: _findBinary(spec)))
      .toList(growable: false);

  /// Busca un CLI por nombre/alias (`opencode`, `codex`, etc.).
  static DetectedLocalCli? findById(String id) {
    final key = id.trim().toLowerCase();
    for (final spec in catalog) {
      if (spec.id == key) {
        return DetectedLocalCli(spec: spec, executablePath: _findBinary(spec));
      }
    }
    return null;
  }

  /// Registra el comando `clis` y los comandos directos de cada CLI en [register].
  static void registerTerminalCommands(
    void Function(String name, CmdFn fn) register,
    ProcessResult Function(String exe, List<String> args, {bool runInShell}) runSync,
  ) {
    register('clis', (a, c, o, af) {
      for (final item in discoverAll()) {
        if (item.installed) {
          final hint = item.spec.supportsLocalOpenAi
              ? ' [OpenAI local: http://127.0.0.1:8080/v1]'
              : '';
          o('${item.spec.id}: ${item.executablePath}$hint', Ln.success);
        } else {
          o('${item.spec.id}: no detectado', Ln.info);
        }
      }
    });

    for (final spec in catalog) {
      register(spec.id, (a, c, o, af) {
        final exe = findById(spec.id)?.executablePath;
        if (exe == null || exe.isEmpty) {
          o('${spec.label} (${spec.id}) no está instalado en PATH.', Ln.warn);
          return;
        }
        o('${spec.label}: $exe', Ln.success);
        if (a.isEmpty) return;
        final res = Platform.isWindows && exe.toLowerCase().endsWith('.cmd')
            ? runSync('cmd.exe', <String>['/c', exe, ...a])
            : runSync(exe, a);
        final out = (res.stdout as String? ?? '').trim();
        final err = (res.stderr as String? ?? '').trim();
        if (out.isNotEmpty) o(out, Ln.info);
        if (err.isNotEmpty) o(err, res.exitCode == 0 ? Ln.info : Ln.stderr);
      });
    }
  }

  static String? _findBinary(LocalCliSpec spec) {
    for (final bin in spec.binaries) {
      final resolved = _whereOrWhich(bin);
      if (resolved != null) return resolved;
    }
    for (final dir in _commonUserBinDirs()) {
      for (final bin in spec.binaries) {
        final candidate = File('$dir${Platform.pathSeparator}$bin');
        if (candidate.existsSync()) return candidate.path;
      }
    }
    return null;
  }

  static String? _whereOrWhich(String bin) {
    try {
      final res = Platform.isWindows
          ? Process.runSync('where.exe', <String>[bin])
          : Process.runSync('sh', <String>['-c', 'command -v "$bin"']);
      if (res.exitCode != 0) return null;
      final first = (res.stdout as String? ?? '')
          .split(RegExp(r'\r?\n'))
          .map((l) => l.trim())
          .firstWhere((l) => l.isNotEmpty, orElse: () => '');
      return first.isEmpty ? null : first;
    } catch (_) {
      return null;
    }
  }

  static List<String> _commonUserBinDirs() {
    final env = Platform.environment;
    final home = env['USERPROFILE'] ?? env['HOME'] ?? '';
    final appData = env['APPDATA'] ?? '';
    final localApp = env['LOCALAPPDATA'] ?? '';
    final sep = Platform.pathSeparator;
    return <String>[
      if (appData.isNotEmpty) '$appData${sep}npm',
      if (home.isNotEmpty) '$home$sep.cargo${sep}bin',
      if (home.isNotEmpty) '$home$sep.local${sep}bin',
      if (home.isNotEmpty) '$home$sep.bun${sep}bin',
      if (localApp.isNotEmpty) '$localApp${sep}Programs',
    ];
  }
}
