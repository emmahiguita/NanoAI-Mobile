import 'package:flutter/material.dart';
import 'package:nanoai/core/services/package_service.dart';
import 'package:nanoai/core/services/rootfs_manager.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

/// Utilidades de aprovisionamiento previo y verificación de geometría del escritorio VNC.
class VncConnectionHelper {
  /// Asegura que rootfs, paquetes gráficos X11 y el daemon `Xvnc` estén activos.
  static Future<bool> ensureDesktopStarted({
    required RootfsManager rootfs,
    required PackageService pkg,
    required int port,
    required String vncPassword,
    required bool Function() isMounted,
    required void Function(String status, String detail) onProgress,
  }) async {
    onProgress('Preparando Linux...', 'Verificando rootfs antes de lanzar Xvnc.');
    var rootfsReady = await rootfs.checkInstalled();
    if (!rootfsReady) {
      if (!isMounted()) return false;
      onProgress('Instalando rootfs Linux...', 'Descargando y extrayendo bootstrap Termux.');
      rootfsReady = await rootfs.install();
    }
    if (!isMounted()) return false;
    if (!rootfsReady) {
      onProgress('Rootfs no instalado', 'No se pudo preparar Linux. Revisa red, almacenamiento y logcat.');
      return false;
    }

    final statusBefore = await pkg.getDesktopStatus();
    if (!isMounted()) return false;
    if (statusBefore.running && statusBefore.reachable) return true;

    if (!statusBefore.installed || !statusBefore.graphicalExtras) {
      onProgress('Preparando entorno gráfico...', 'Validando/instalando Xvnc, Openbox, xterm y XKB.');
      final graphicalReady = await pkg.installGraphical();
      if (!isMounted()) return false;
      if (!graphicalReady) {
        onProgress('Entorno gráfico incompleto', 'No se pudo instalar Xvnc/Openbox. Revisa logcat: exec_bin y vnc-service.');
        return false;
      }
    }

    onProgress('Iniciando servidor VNC...', 'Arrancando Xvnc y Openbox en 127.0.0.1:$port.');
    final started = await pkg.startDesktop(vncPassword: vncPassword, width: 1280, height: 720);
    if (!isMounted()) return false;
    if (!started) {
      onProgress('Xvnc no arrancó', 'El servicio VNC devolvió error. Revisa logcat: vnc-service.');
      return false;
    }
    return true;
  }

  /// Indica si la orientación o relación de aspecto del framebuffer difiere >10% de la pantalla.
  static bool hasFramebufferMismatch(VncClient? client, Size viewport, double dpr) {
    if (client == null || !client.isInitialized) return false;
    if (client.fbWidth <= 0 || client.fbHeight <= 0) return false;
    if (viewport.width <= 0 || viewport.height <= 0 || dpr <= 0) return false;
    final targetW = viewport.width * dpr;
    final targetH = viewport.height * dpr;
    final fbLandscape = client.fbWidth >= client.fbHeight;
    final targetLandscape = targetW >= targetH;
    if (fbLandscape != targetLandscape) return true;
    final currentRatio = client.fbWidth / client.fbHeight;
    final targetRatio = targetW / targetH;
    return ((currentRatio / targetRatio) - 1).abs() > 0.10;
  }
}
