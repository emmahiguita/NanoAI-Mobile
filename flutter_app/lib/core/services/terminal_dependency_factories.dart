part of 'terminal_dependencies.dart';

// Los constructores inyectables mantienen el mismo contrato para la consola y
// los consumidores del entorno compartido.
typedef ShellFactory = IBinExecutor Function(RootfsManager rootfs);
typedef ProotFactory = ProotManager Function(IBinExecutor shell);
typedef KaliFactory =
    KaliManager Function({
      required ProotManager proot,
      required IBinExecutor shell,
    });
typedef DockerFactory =
    DockerManager Function({
      required ProotManager proot,
      required IBinExecutor shell,
    });
typedef UbuntuFactory =
    UbuntuDistribution Function({
      required ProotManager proot,
      required IBinExecutor shell,
    });
typedef AlpineFactory =
    AlpineDistribution Function({
      required ProotManager proot,
      required IBinExecutor shell,
    });

/// Conecta el shell concreto con el rootfs compartido.
IBinExecutor _defaultShellFactory(RootfsManager rootfs) =>
    ShellExecutor(rootfs: rootfs);

/// Reutiliza el mismo ejecutor para preparar entornos PRoot.
ProotManager _defaultProotFactory(IBinExecutor shell) => ProotManager(shell);

/// Entrega Kali con los gestores del entorno actual.
KaliManager _defaultKaliFactory({
  required ProotManager proot,
  required IBinExecutor shell,
}) => KaliManager(proot: proot, shell: shell);

/// Entrega Docker con los gestores del entorno actual.
DockerManager _defaultDockerFactory({
  required ProotManager proot,
  required IBinExecutor shell,
}) => DockerManager(proot: proot, shell: shell);

/// Encapsula el gestor de Ubuntu detrás del contrato de distribución.
UbuntuDistribution _defaultUbuntuFactory({
  required ProotManager proot,
  required IBinExecutor shell,
}) => UbuntuDistribution(
  ubuntuManager: UbuntuManager(proot: proot, shell: shell),
);

/// Encapsula el gestor ligero de Alpine ARM64 detrás del contrato de distribución.
AlpineDistribution _defaultAlpineFactory({
  required ProotManager proot,
  required IBinExecutor shell,
}) => AlpineDistribution(
  manager: AlpineManager(proot: proot, shell: shell),
);
