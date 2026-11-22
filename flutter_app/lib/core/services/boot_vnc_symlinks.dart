import 'dart:io';

/// Administra enlaces simbólicos de compatibilidad y rutas XKB dentro del rootfs.
///
/// Se separa de `BootVncSetup` para aislar la reparación de symlinks relativos
/// (evitando enlaces rotos heredados de paquetes Termux hacia `com.termux`)
/// de la verificación de librerías y despliegue de binarios.
class BootVncSymlinks {
  const BootVncSymlinks();

  /// Crea enlaces de compatibilidad `/data/data/.../f` hacia [usr] (best-effort).
  void ensureCompatibilityLinks(String usr) {
    void ensureLink(String path) {
      try {
        final link = Link(path);
        if (!link.existsSync()) link.createSync(usr, recursive: false);
      } catch (_) {
        // Best effort: algunos builds de Android restringen symlinks externos.
      }
    }

    ensureLink('/data/data/dev.nanoai.mobile/f');
    try {
      final canonicalAppDir = Directory(usr).parent.parent.parent.path;
      ensureLink('$canonicalAppDir/f');
    } catch (_) {}
  }

  /// Garantiza symlinks relativos válidos para `share/X11/xkb` y sus subdirectorios.
  void ensureXkbSymlinks(String usr) {
    _forceRelativeLink('$usr/share/X11/xkb', '../xkeyboard-config-2');
    for (final dir in const [
      'compat',
      'geometry',
      'keycodes',
      'rules',
      'symbols',
      'types',
    ]) {
      _forceRelativeLink('$usr/$dir', 'share/xkeyboard-config-2/$dir');
    }
  }

  /// Crea o corrige un symlink relativo en [linkPath] apuntando a [expectedTarget].
  ///
  /// Termux empaqueta `share/X11/xkb` apuntando a `/data/data/com.termux/...`;
  /// comparar el target real evita dejar symlinks rotos que hacen fallar `Xvnc`.
  void _forceRelativeLink(String linkPath, String expectedTarget) {
    try {
      final link = Link(linkPath);
      if (link.existsSync()) {
        String? current;
        try {
          current = link.targetSync();
        } catch (_) {
          current = null;
        }
        if (current == expectedTarget) return;
        link.deleteSync();
      } else {
        final type = FileSystemEntity.typeSync(linkPath, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          Directory(linkPath).deleteSync(recursive: true);
        } else if (type == FileSystemEntityType.file) {
          File(linkPath).deleteSync();
        }
      }
      link.createSync(expectedTarget, recursive: false);
    } catch (_) {
      // Best effort: algunos builds de Android niegan symlinks.
    }
  }
}
