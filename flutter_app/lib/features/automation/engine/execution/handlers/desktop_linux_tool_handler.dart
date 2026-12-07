import 'dart:io';

import '../tool_call.dart';
import '../tool_registry.dart';
import '../../../executors/desktop/desktop_linux_tool_executor.dart';
import 'linux_tool_handler.dart';

/// Handler Linux que usa el host real en Windows/macOS/Linux y el backend
/// Android (rootfs/toybox) en móvil.
///
/// **QUÉ HACE:** Sustituye la ejecución `/system/bin/sh` por
/// [DesktopLinuxToolExecutor] cuando la app corre como escritorio.
/// **CÓMO FUNCIONA:** Subclase mínima: mantiene intacto el handler histórico y
/// solo intercepta la plataforma de escritorio.
/// **POR QUÉ:** Evita tocar un archivo heredado cerca del límite de 200 líneas.
class DesktopAwareLinuxToolHandler extends LinuxToolHandler {
  DesktopAwareLinuxToolHandler({super.adapter});

  @override
  Future<String> executeLinuxTool(ToolCall call, ToolRegistry registry) {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return DesktopLinuxToolExecutor().execute(call, registry);
    }
    return super.executeLinuxTool(call, registry);
  }
}
