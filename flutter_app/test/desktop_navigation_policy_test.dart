// QUÉ HACE: Verifica cuándo se muestra navegación de escritorio según plataforma y ancho.
// CÓMO FUNCIONA: Comprueba la política compartida de breakpoints sin montar pantallas.
// POR QUÉ: El rail nativo es desktop; el rail web requiere espacio suficiente.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';

void main() {
  test('La política desktop separa nativo, móvil ancho y Flutter web', () {
    expect(
      NanoBreakpoints.usesDesktopNavigation(
        width: 1024,
        isWeb: false,
        platform: TargetPlatform.windows,
      ),
      isTrue,
    );
    expect(
      NanoBreakpoints.usesDesktopNavigation(
        width: 1600,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
    expect(
      NanoBreakpoints.usesDesktopNavigation(
        width: 1079,
        isWeb: true,
        platform: TargetPlatform.windows,
      ),
      isFalse,
    );
    expect(
      NanoBreakpoints.usesDesktopNavigation(
        width: 1080,
        isWeb: true,
        platform: TargetPlatform.windows,
      ),
      isTrue,
    );
  });
}
