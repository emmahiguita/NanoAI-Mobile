import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

/// QUÉ HACE:
/// Contenedor canónico Material 3 Expressive para subpantallas de cuenta
/// (`AccountDetailScreen`), aplicando Window Size Classes, adaptación a 2 paneles
/// en modo horizontal/expandido y reserva segura bajo el dock flotante.
///
/// CÓMO FUNCIONA:
/// - Calcula márgenes horizontales M3 (`16dp` en móvil compacto, `24dp` en medium+).
/// - En ancho `expanded`+ (> 640dp o modo horizontal con panel secundario), organiza
///   [primary] y [secondary] en diseño de dos columnas con espaciador de `24dp`.
/// - Reserva `bottomClearance` real (`kNanoBarScrollReserve` /
///   `kNanoBarScrollReserveLandscape`) para que el dock inferior nunca oculte la
///   última acción ni la versión de la app.
///
/// POR QUÉ:
/// Garantiza que `Mi cuenta`, `Seguridad`, `Cuenta de Google` y `Ayuda` nunca queden
/// solapadas por la cápsula de navegación inferior (< 199 líneas).
class ProfileM3Container extends StatelessWidget {
  const ProfileM3Container({
    super.key,
    required this.primary,
    this.secondary,
    this.maxWidth = 640,
  });

  final Widget primary;
  final Widget? secondary;
  final double maxWidth;

  /// Construye el contenedor desplazable con márgenes M3 y reserva inferior del dock.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final isLandscape = media.orientation == Orientation.landscape;
        final bp = NanoBreakpoints.of(constraints.maxWidth);
        final isCompact = bp == NanoBreakpoint.compact;
        final isTwoPane =
            secondary != null &&
            (constraints.maxWidth >= 640 ||
                bp == NanoBreakpoint.expanded ||
                bp == NanoBreakpoint.large ||
                bp == NanoBreakpoint.ultrawide);
        final hMargin = isCompact ? 16.0 : 24.0;
        final bottomClearance = math.max(
          isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
          media.padding.bottom + 24.0,
        );

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(hMargin, 8, hMargin, bottomClearance),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTwoPane ? 960 : maxWidth,
              ),
              child: isTwoPane
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: primary),
                        const SizedBox(width: 24),
                        Expanded(flex: 5, child: secondary!),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        primary,
                        if (secondary != null) secondary!,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
