import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../../../core/widgets/navigation/nano_shell_bar_scope.dart';
import '../../../../core/widgets/payments/nano_payment_methods.dart';

/// QUÉ HACE:
/// Pantalla de contribución voluntaria al desarrollo de Nano (`/account/support`).
///
/// CÓMO FUNCIONA:
/// - Muestra los medios de aporte confirmados mediante [NanoPaymentMethods].
/// - Declara explícitamente que el aporte es libre y no bloquea ni acredita funciones.
/// - Reserva espacio inferior para el dock flotante y envuelve el árbol en `Overlay.wrap`.
///
/// POR QUÉ:
/// Mantiene coherencia visual con `Mi perfil` y evita que el dock tape los botones de pago (< 199 líneas).
class SupportNanoScreen extends StatelessWidget {
  const SupportNanoScreen({super.key});

  /// Construye el contenido desplazable con la reserva compartida del dock flotante.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final bottomClearance = math.max(
      isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
      media.padding.bottom + 24.0,
    );

    return Material(
      color: colors.backgroundPrimary,
      child: Overlay.wrap(
        child: Scaffold(
          backgroundColor: colors.backgroundPrimary,
          appBar: AppBar(
            title: const Text('Apoyar a Nano'),
            titleTextStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              tooltip: 'Atrás',
              icon: Icon(CupertinoIcons.back, color: colors.onSurface, size: 22),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/account'),
            ),
          ),
          body: NanoShellBarScope(
            slotId: 'support-payments',
            child: SafeArea(
              top: false,
              bottom: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 16, 20, bottomClearance),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Gracias por apoyar a Nano',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'El aporte es voluntario y no otorga suscripciones ni ventajas digitales.',
                        ),
                        const SizedBox(height: 24),
                        const NanoPaymentMethods(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
