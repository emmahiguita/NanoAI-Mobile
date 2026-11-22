import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:nanoai/core/services/boot_package_catalog.dart';
import 'package:nanoai/core/services/boot_vnc_setup.dart';

/// Administra el despliegue atómico de assets de escritorio (`hud.py`,
/// `nano-info`) y la configuración inicial de `.bashrc` en el home de Nano.
///
/// Se conecta con `BootOrchestrator` y reutiliza `BootVncSetup.chmodExecutable`
/// para mantener la actualización por comparación de bytes sin duplicar lógica.
class BootDesktopAssets {
  const BootDesktopAssets({BootVncSetup vncSetup = const BootVncSetup()})
    : _vncSetup = vncSetup;

  final BootVncSetup _vncSetup;

  /// Despliega los assets administrados del escritorio comparando contenido exacto.
  ///
  /// Evita el fallo de comparar solo longitud de archivo cuando cambia el código
  /// manteniendo el mismo tamaño, y escribe mediante archivo temporal atómico.
  Future<void> deployDesktopEyeCandy(String? usr) async {
    if (usr == null) return;

    final nanoDir = File(usr).parent.path;
    final homeDir = Directory('$nanoDir/home');
    if (!homeDir.existsSync()) return;

    final managedDir = Directory('${homeDir.path}/.nano-managed');
    if (!managedDir.existsSync()) managedDir.createSync(recursive: true);
    final marker = File('${managedDir.path}/desktop-assets.version');
    var deployed = true;

    for (final entry in const [
      ('assets/exe/hud.py', 'home/.hud.py', false),
      ('assets/exe/nano-info', 'usr/bin/nano-info', true),
    ]) {
      try {
        final data = await rootBundle.load(entry.$1);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (bytes.isEmpty) {
          deployed = false;
          continue;
        }
        final target = File('$nanoDir/${entry.$2}');
        target.parent.createSync(recursive: true);
        final unchanged =
            target.existsSync() && listEquals(target.readAsBytesSync(), bytes);
        if (!unchanged) {
          _writeAtomicBytes(target, bytes);
          debugPrint(
            '[boot] desktop asset actualizado: ${entry.$2} '
            '(${bytes.length} bytes)',
          );
        }
        if (entry.$3) _vncSetup.chmodExecutable(target.path);
      } catch (e) {
        deployed = false;
        debugPrint('[boot] desktop asset ${entry.$2}: $e');
      }
    }

    if (deployed) {
      _writeAtomicBytes(
        marker,
        utf8.encode('${BootPackageCatalog.desktopAssetsVersion}\n'),
      );
      debugPrint(
        '[boot] desktop assets version=${BootPackageCatalog.desktopAssetsVersion}',
      );
    }
  }

  /// Crea `~/.bashrc` por defecto si aún no existe en el home del rootfs.
  void setupBashrc(String? usr) {
    if (usr == null) return;

    final homeDir = Directory('${File(usr).parent.path}/home');
    if (!homeDir.existsSync()) homeDir.createSync(recursive: true);

    final bashrc = File('${homeDir.path}/.bashrc');
    if (bashrc.existsSync()) return;

    bashrc.writeAsStringSync(r'''
# NanoAI Terminal .bashrc
export PS1='\[\e[32m\]\u@nano\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ '
export LS_COLORS='di=34:ln=35:so=32:pi=33:ex=31:bd=34;46:cd=34;43:su=30;41:sg=30;46:tw=30;42:ow=30;43'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias l='ls -CF --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias grep='grep --color=auto'
alias df='df -h'
alias free='free -h'
alias pkg='apt'
alias py='python3'
alias nv='nvtop'
export TERM=xterm-256color
export PAGER=less
export EDITOR=vim
''');
    debugPrint('[boot] .bashrc created at ${homeDir.path}');
  }

  void _writeAtomicBytes(File target, List<int> bytes) {
    final temporary = File('${target.path}.nano-tmp');
    temporary.writeAsBytesSync(bytes, flush: true);
    if (target.existsSync()) target.deleteSync();
    temporary.renameSync(target.path);
  }
}
