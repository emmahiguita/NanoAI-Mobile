import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/nano_route_policy.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_breakpoint.dart';
import '../../../../core/theme/nano_type.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/widgets/nano_owl_avatar.dart';
import '../../application/account_providers.dart';
import '../../domain/auth_state.dart';

/// QUÉ HACE:
/// Pantalla guardiana de sesión (Session Gate) para Nano Mobile.
///
/// CÓMO FUNCIONA:
/// Observa reactivamente el [sessionGateProvider]. Mientras se inicializa,
/// muestra el búho Nano en estado `thinking`. Una vez resuelta la sesión:
/// - Si está autenticado (online u offline) → redirige a `/dashboard`.
/// - Si no tiene sesión → redirige a `/auth/login`.
/// - Si requiere verificar email → redirige a `/auth/verify-email`.
///
/// POR QUÉ:
/// Garantiza la regla 2: nunca mostrar la pantalla de Login por un instante si
/// el usuario ya contaba con una sesión válida persistida.
class SessionGateScreen extends ConsumerStatefulWidget {
  const SessionGateScreen({super.key, this.nextRoute});

  /// Ruta sanitizada opcional a la que se redirige tras confirmar una sesión válida.
  final String? nextRoute;

  @override
  ConsumerState<SessionGateScreen> createState() => _SessionGateScreenState();
}

class _SessionGateScreenState extends ConsumerState<SessionGateScreen> {
  bool _redirectScheduled = false;

  /// Solo los resultados definitivos de sesión salen de esta pantalla.
  String? _destination(AuthStatus status) => switch (status) {
    AuthStatus.authenticated ||
    AuthStatus.offlineAuthenticated => _resolvedAuthenticatedTarget(),
    AuthStatus.unauthenticated => '/auth/login',
    AuthStatus.emailVerificationRequired => '/auth/verify-email',
    _ => null,
  };

  /// Garantiza que la ruta diferida tras autenticación sea válida y no vuelva a auth.
  String _resolvedAuthenticatedTarget() {
    final sanitized = NanoRoutePolicy.sanitizeExternalRoute(
      widget.nextRoute,
      fallback: '/dashboard',
    );
    return NanoRoutePolicy.isAuthRoute(sanitized) ? '/dashboard' : sanitized;
  }

  /// Relee la sesión antes de navegar para descartar resultados ya reemplazados.
  void _scheduleRedirect(AuthStatus status) {
    if (_redirectScheduled || _destination(status) == null) return;
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _redirectScheduled = false;
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final path = _destination(ref.read(sessionGateProvider).status);
      if (path != null) context.go(path);
    });
  }

  /// Muestra el estado sin tapar recortes ni recortar texto con Dynamic Type.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final status = ref.watch(
      sessionGateProvider.select((value) => value.status),
    );
    _scheduleRedirect(status);
    final disabled = status == AuthStatus.accountDisabled;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: TweenAnimationBuilder<double>(
                  // Revela el estado de sesión una sola vez; NanoMotion lo deja estático si se reduce movimiento.
                  tween: Tween<double>(begin: reducedMotion ? 1 : 0.94, end: 1),
                  duration: NanoMotion.adapt(
                    context,
                    NanoMotionDurations.emphasized,
                  ),
                  curve: NanoMotionCurves.emphasized,
                  builder: (context, progress, child) => Opacity(
                    opacity: progress,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - progress)),
                      child: child,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: NanoBreakpoints.compactMax,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(NanoSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          NanoOwlAvatar(
                            size: disabled ? 64 : 80,
                            state: disabled
                                ? NanoOwlState.error
                                : NanoOwlState.thinking,
                          ),
                          const SizedBox(height: NanoSpacing.lg),
                          Text(
                            disabled ? 'Cuenta inhabilitada' : 'NANO AI',
                            style: disabled
                                ? NanoType.headline(colors.error)
                                : NanoType.title(colors.onSurface),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: NanoSpacing.sm),
                          Text(
                            disabled
                                ? 'Esta cuenta ha sido desactivada. Por favor ponte en contacto con soporte técnico.'
                                : 'Inicializando entorno seguro...',
                            style: disabled
                                ? NanoType.body(colors.onSurfaceVariant)
                                : NanoType.caption(colors.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                          if (!disabled) ...[
                            const SizedBox(height: NanoSpacing.lg),
                            SizedBox(
                              width: 168,
                              child: Semantics(
                                label: 'Comprobando la sesión',
                                child: const LinearProgressIndicator(
                                  minHeight: 2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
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
