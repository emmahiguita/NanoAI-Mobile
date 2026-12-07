part of 'terminal_core.dart';

/// Registro de CLIs de desarrollo (reales y bridge local).
///
/// **QUÉ HACE:** Publica `opencode`/`codex` apuntando al binario real del
/// sistema y `nano-opencode`/`nano-codex`/`nano-agy` al bridge de Nano.
/// **CÓMO FUNCIONA:** Los wrappers antiguos ya no se instalan, por lo que
/// `opencode`/`codex` resuelven el CLI real si está en PATH; si no, la shell
/// muestra el error honesto.
/// **POR QUÉ:** Antes el instalador sobrescribía los CLIs reales con un shim
/// que solo chateaba con el motor local.
mixin _TerminalCliRegistry on _TerminalStateBase {
  @override
  Future<void> _ptyOpen(
    List<String> argv, {
    Map<String, String>? env,
    String? ldPreload,
    void Function(String, Ln)? o,
  });

  @override
  Future<bool> _ensureAgyBridgeReady();

  Future<void> _runDirectCli(
    String cli,
    List<String> args,
    void Function(String, Ln) o,
  );

  /// Registra los comandos de CLIs en el dispatcher del terminal.
  void _registerCompanionClis(void Function(String, CmdFn) r) {
    r('opencode', (args, _, out, __) async {
      await _ensureAgyBridgeReady();
      await _ptyOpen(['opencode', ...args], o: out);
    });
    r('codex', (args, _, out, __) async {
      await _ensureAgyBridgeReady();
      await _ptyOpen(['codex', ...args], o: out);
    });
    r('nano-opencode', (args, _, out, __) async {
      await _ensureAgyBridgeReady();
      await _runDirectCli('nano-opencode', args, out);
    });
    r('nano-codex', (args, _, out, __) async {
      await _ensureAgyBridgeReady();
      await _runDirectCli('nano-codex', args, out);
    });
    r('nano-agy', (args, _, out, __) async {
      await _ensureAgyBridgeReady();
      await _runDirectCli('nano-agy', args, out);
    });
    r('proyecto', (args, _, out, __) => _projectCommand(args, out));
    r('project', (args, _, out, __) => _projectCommand(args, out));
  }

  /// Comandos de proyecto para conectar/auditar sin depender del modelo.
  Future<void> _projectCommand(
    List<String> args,
    void Function(String, Ln) out,
  ) async {
    final sub = args.isEmpty ? 'actual' : args.first.toLowerCase();
    final rest = args.length > 1 ? args.skip(1).join(' ').trim() : '';
    switch (sub) {
      case 'abrir' || 'open':
        if (rest.isEmpty) {
          out('Uso: proyecto abrir <ruta_absoluta>', Ln.warn);
          return;
        }
        try {
          final project = await ProjectRegistry.instance.open(rest);
          out(
            'Proyecto conectado: ${project.name} · ${project.rootPath}\n'
            '${project.fileCount} archivos · stack ${project.stack}',
            Ln.success,
          );
        } catch (error) {
          out('No se pudo conectar: $error', Ln.stderr);
        }
      case 'listar' || 'list':
        final projects = ProjectRegistry.instance.projects;
        final activeId = ProjectRegistry.instance.active?.id;
        if (projects.isEmpty) {
          out('No hay proyectos conectados.', Ln.info);
          return;
        }
        for (final project in projects) {
          out(
            '${project.id == activeId ? '* ' : '- '}${project.name} · ${project.rootPath}',
            Ln.stdout,
          );
        }
      case 'auditar' || 'audit':
        try {
          final report = await ProjectRegistry.instance.audit();
          out(report.toMarkdown(), Ln.stdout);
        } catch (error) {
          out('Auditoría falló: $error', Ln.stderr);
        }
      case 'cerrar' || 'close':
        await ProjectRegistry.instance.clearActive();
        out('Proyecto activo cerrado.', Ln.info);
      default:
        final project = ProjectRegistry.instance.active;
        out(
          project == null
              ? 'Sin proyecto activo. Usa: proyecto abrir <ruta>'
              : 'Activo: ${project.name} · ${project.rootPath} · ${project.fileCount} archivos',
          Ln.info,
        );
    }
  }
}
