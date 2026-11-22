import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import 'nano_profile_section_shell.dart';

/// QUÉ HACE:
/// Contenedor adaptable vertical y horizontal (2 columnas) para `Mi perfil` con
/// reserva geométrica real bajo el dock inferior flotante (`NanoStandaloneDockLayer`).
///
/// CÓMO FUNCIONA:
/// - Detecta orientación y ancho (`constraints.maxWidth >= 600` o modo horizontal
///   con `maxWidth >= 520`) para organizar [primary] (portada + identidad) a la
///   izquierda y [secondary] (redes + fotos + acciones de cuenta) a la derecha.
/// - En pantallas verticales apila [primary] y [secondary] separados por
///   [NanoProfileDivider].
/// - Calcula `bottomClearance` usando `kNanoBarScrollReserve` /
///   `kNanoBarScrollReserveLandscape` para que la cápsula flotante nunca tape el
///   último elemento interactivo ni la etiqueta de versión.
///
/// POR QUÉ:
/// Cumple los invariantes visuales de Nano Mobile: cero solapamiento con el dock
/// inferior y diseño horizontal compacto, organizado y profesional (< 199 líneas).
class NanoProfileBodyLayout extends StatelessWidget {
  const NanoProfileBodyLayout({
    super.key,
    required this.primary,
    required this.secondary,
  });

  /// Columna principal: cabecera de portada, avatar e identidad del usuario.
  final Widget primary;

  /// Columna secundaria: enlaces sociales, galería de fotos y acciones de cuenta.
  final Widget secondary;

  /// Construye la disposición responsiva de 1 o 2 paneles según espacio y orientación.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final media = MediaQuery.of(context);
      final isLandscape = media.orientation == Orientation.landscape;
      final twoPane =
          constraints.maxWidth >= 640 ||
          (isLandscape && constraints.maxWidth >= 520);
      final hPad = twoPane ? 20.0 : 16.0;
      final topPad = isLandscape ? 6.0 : 10.0;
      final bottomClearance = math.max(
        isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
        media.padding.bottom + 28.0,
      );

      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomClearance),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: twoPane ? 980 : 600),
            child: twoPane
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: primary),
                      const SizedBox(width: 24),
                      Expanded(flex: 6, child: secondary),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      primary,
                      const NanoProfileDivider(verticalSpacing: 14),
                      secondary,
                    ],
                  ),
          ),
        ),
      );
    },
  );
}
