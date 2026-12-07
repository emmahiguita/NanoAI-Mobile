// nano_route_error_screen.dart — Pantalla de recuperación ante rutas desconocidas.
//
// QUÉ HACE:
// Reemplaza la vista de error por defecto de `GoRouter` cuando llega una ruta no
// registrada (deep link obsoleto o intent externo inválido).
//
// CÓMO FUNCIONA:
// Muestra el diagnóstico compacto con tokens de tema Nano y ofrece acciones reales
// para regresar a `/dashboard` o volver atrás si el historial lo permite.
//
// POR QUÉ EXISTE:
// Garantiza que ningún fallo de enrutamiento deje al usuario atrapado en una pantalla
// técnica sin salida ni acceso al shell principal.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import '../theme/nano_breakpoint.dart';
import '../theme/nano_type.dart';

/// Vista de recuperación limpia cuando `GoRouter` no encuentra coincidencia para una ruta.
class NanoRouteErrorScreen extends StatelessWidget {
  const NanoRouteErrorScreen({super.key, required this.attemptedLocation});

  /// Ruta solicitada que no coincidió con ninguna entrada del enrutador.
  final String attemptedLocation;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final canPop = context.canPop();

    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(NanoSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: NanoBreakpoints.compactMax,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.compass,
                    size: 52,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: NanoSpacing.md),
                  Text(
                    'Ruta no disponible',
                    style: NanoType.headline(colors.onSurface),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: NanoSpacing.sm),
                  Text(
                    'No encontramos «$attemptedLocation» en Nano Mobile.',
                    style: NanoType.body(colors.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: NanoSpacing.lg),
                  Wrap(
                    spacing: NanoSpacing.sm,
                    runSpacing: NanoSpacing.sm,
                    alignment: WrapAlignment.center,
                    children: [
                      if (canPop)
                        OutlinedButton.icon(
                          onPressed: () => context.pop(),
                          icon: const Icon(CupertinoIcons.back, size: 16),
                          label: const Text('Volver'),
                        ),
                      FilledButton.icon(
                        onPressed: () => context.go('/dashboard'),
                        icon: const Icon(CupertinoIcons.house_fill, size: 16),
                        label: const Text('Ir a Inicio'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
