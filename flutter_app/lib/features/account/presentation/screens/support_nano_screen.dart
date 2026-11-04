import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/navigation/nano_shell_bar_scope.dart';
import '../../../../core/widgets/payments/nano_payment_methods.dart';

/// Aportes libres al propietario mediante los mismos destinos confirmados del negocio.
/// No desbloquea funciones ni acredita pagos por abrir un enlace.
class SupportNanoScreen extends StatelessWidget {
  const SupportNanoScreen({super.key});

  /// Contenido desplazable con la reserva compartida del dock flotante.
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Apoyar a Nano'),
      leading: BackButton(
        onPressed: () =>
            context.canPop() ? context.pop() : context.go('/account'),
      ),
    ),
    body: NanoShellBarScope(
      slotId: 'support-payments',
      child: SafeArea(
        top: false,
        bottom: false,
        child: Builder(
          builder: (context) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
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
  );
}
