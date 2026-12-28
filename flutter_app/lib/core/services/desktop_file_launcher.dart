import 'dart:io';

/// Lanzador seguro del explorador de archivos nativo en escritorio.
///
/// **QUÉ HACE:**
/// Abre una carpeta o resalta un archivo específico en Windows Explorer,
/// Finder (macOS) o el gestor de archivos Linux (`xdg-open`).
///
/// **CÓMO FUNCIONA:**
/// Valida que la ruta no esté vacía, resuelve la operación de proceso fuera de
/// la capa `presentation` (`Process.run` directo sin shell) y captura errores de
/// E/S para evitar excepciones no controladas en UI.
///
/// **POR QUÉ EXISTE:**
/// Centraliza el lanzamiento nativo de carpetas compartido por Descargas del
/// Navegador y Estudio de Video eliminando duplicación y fugas de capa.
abstract final class DesktopFileLauncher {
  /// Abre el directorio indicado en el explorador del sistema operativo.
  static Future<bool> openDirectory(String dirPath) async {
    final clean = dirPath.trim();
    if (clean.isEmpty) return false;
    return _launch(
      windowsArgs: [clean],
      macArgs: [clean],
      linuxPath: clean,
    );
  }

  /// Selecciona o muestra el archivo indicado dentro de su carpeta en escritorio.
  static Future<bool> revealFile(String filePath) async {
    final clean = filePath.trim();
    if (clean.isEmpty) return false;
    return _launch(
      windowsArgs: ['/select,', clean],
      macArgs: ['-R', clean],
      linuxPath: File(clean).parent.path,
    );
  }

  static Future<bool> _launch({
    required List<String> windowsArgs,
    required List<String> macArgs,
    required String linuxPath,
  }) async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', windowsArgs);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.run('open', macArgs);
        return true;
      }
      if (Platform.isLinux) {
        await Process.run('xdg-open', [linuxPath]);
        return true;
      }
      return false;
    } on ProcessException {
      return false;
    }
  }
}
