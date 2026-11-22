import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../application/account_providers.dart';
import '../widgets/nano_account_section.dart';
import '../widgets/nano_account_tile.dart';

/// QUÉ HACE:
/// Vista minimalista y honesta de `Mi plan` (`/account/subscription`) sin opciones
/// de compra simuladas ni botones no operativos.
///
/// CÓMO FUNCIONA:
/// - Lee reactivamente `planTier` desde `sessionGateProvider`.
/// - Muestra el plan activo (`Gratuito`, `Pro`, `Business`) y las capacidades reales
///   habilitadas localmente en el dispositivo usando [NanoAccountSection] y [NanoAccountTile].
/// - Envuelve la pantalla en `Overlay.wrap` y reserva holgura bajo el dock inferior.
///
/// POR QUÉ:
/// Cumple con Honestidad Radical (Pilar 4 de NanoRuntime) y cero errores de Overlay (< 199 líneas).
class SubscriptionPlansScreen extends ConsumerWidget {
  const SubscriptionPlansScreen({super.key});

  /// Construye la pantalla de plan activo con detalles reales de ejecución local.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final bottomClearance = math.max(
      isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
      media.padding.bottom + 24.0,
    );
    final tier = ref
        .watch(sessionGateProvider.select((s) => s.profile.planTier))
        .trim()
        .toLowerCase();
    final label = switch (tier) {
      'pro' => 'Pro',
      'business' => 'Business',
      _ => 'Gratuito',
    };

    return Material(
      color: colors.backgroundPrimary,
      child: Overlay.wrap(
        child: Scaffold(
          backgroundColor: colors.backgroundPrimary,
          appBar: AppBar(
            title: const Text('Mi plan'),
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
          body: SafeArea(
            top: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomClearance),
              children: [
                NanoAccountSection(
                  title: 'Suscripción activa',
                  children: [
                    NanoAccountTile(
                      icon: CupertinoIcons.sparkles,
                      title: 'Plan actual',
                      subtitle: 'Ejecución local soberana en tu dispositivo',
                      trailing: Text(
                        label,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const NanoAccountTile(
                      icon: Icons.memory_rounded,
                      title: 'Modelos locales y terminal Linux',
                      subtitle: 'Incluidos sin límite de tokens en el teléfono',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
