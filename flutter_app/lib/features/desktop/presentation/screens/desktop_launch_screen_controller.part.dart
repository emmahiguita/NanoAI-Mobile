part of 'desktop_launch_screen.dart';

extension _DesktopLaunchController on _DesktopLaunchScreenState {
  void _startStopwatch() {
    _elapsedSeconds = 0;
    _stopwatchTimer?.cancel();
    _stopwatchTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  void _stopStopwatch() => _stopwatchTimer?.cancel();

  String get _formattedTime {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    try {
      final rootfsReady = await _rootfs.checkInstalled();
      final desktopStatus = await _pkg.getDesktopStatus();
      if (!mounted) return;
      setState(() {
        _rootfsReady = rootfsReady;
        _desktopReady = desktopStatus.reachable;
        _killedByOs = desktopStatus.wasKilledByOs;
        if (_desktopReady) {
          _status = 'Escritorio Linux activo';
          _detail = 'Xvnc respondiendo en 127.0.0.1:$_port.';
          _stageLabel = 'En ejecución';
          _progress = 1.0;
        } else if (_busy) {
          // Mantener etapa de progreso en curso
        } else if (_rootfsReady) {
          _status = 'Escritorio Linux listo';
          _detail = 'Entorno instalado. Toca arrancar para iniciar sesión.';
          _stageLabel = 'Listo para inicio';
          _progress = 0.0;
        } else {
          _status = 'Entorno no configurado';
          _detail = 'Los componentes gráficos se configurarán al iniciar.';
          _stageLabel = 'Requiere inicio';
          _progress = 0.0;
        }
      });
    } catch (_) {}
  }

  Future<void> _probeOnly() async {
    if (!mounted || _busy) return;
    try {
      final status = await _pkg.getDesktopStatus();
      if (!mounted) return;
      if (status.reachable != _desktopReady || status.wasKilledByOs != _killedByOs) {
        setState(() {
          _desktopReady = status.reachable;
          _killedByOs = status.wasKilledByOs;
          if (_desktopReady) {
            _status = 'Escritorio Linux activo';
            _detail = 'Xvnc respondiendo en 127.0.0.1:$_port.';
            _stageLabel = 'En ejecución';
            _progress = 1.0;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _prepareStartAndEnter() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _progress = 0.15;
      _stageLabel = 'Iniciando...';
      _status = 'Preparando entorno';
      _detail = 'Comprobando estado previo y liberando recursos...';
    });
    _startStopwatch();
    try {
      if (!_rootfsReady) {
        setState(() {
          _progress = 0.35;
          _stageLabel = 'Instalando base';
          _status = 'Preparando archivos base';
          _detail = 'Configurando entorno inicial...';
        });
        final ok = await _rootfs.install();
        if (!ok) {
          _stopStopwatch();
          if (mounted) {
            setState(() {
              _busy = false;
              _progress = 0.0;
              _status = 'Fallo en la instalación';
              _detail = 'No se pudo instalar el entorno base.';
            });
          }
          return;
        }
        if (!mounted) {
          _stopStopwatch();
          return;
        }
        _rootfsReady = true;
      }
      setState(() {
        _progress = 0.70;
        _stageLabel = 'Arrancando Xvnc';
        _status = 'Iniciando servidor gráfico';
        _detail = 'Iniciando servidor Xvnc y gestor Openbox...';
      });
      await _pkg.startDesktop(
        vncPassword: ref.read(settingsProvider).vncPassword,
        width: 1280,
        height: 720,
      );
      _stopStopwatch();
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 1.0;
          _stageLabel = 'Listo';
        });
        context.pushReplacement('/desktop/vnc?port=$_port');
      }
    } catch (e) {
      _stopStopwatch();
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0.0;
          _status = 'Error al arrancar';
          _detail = '$e';
        });
      }
    }
  }

  Future<void> _stop() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _pkg.stopDesktop();
      if (mounted) {
        setState(() {
          _desktopReady = false;
          _status = 'Escritorio detenido';
          _detail = 'Servidor gráfico cerrado.';
          _stageLabel = 'Detenido';
          _progress = 0.0;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Error al detener';
          _detail = '$e';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
