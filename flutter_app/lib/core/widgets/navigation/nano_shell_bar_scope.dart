import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_nav_constants.dart';
import 'nano_nav_mode_provider.dart';

/// Inyecta la reserva inferior del dock flotante mediante `MediaQuery` sin recortar el viewport.
///
/// 1. Qué hace: Calcula el espacio requerido por la cápsula de navegación inferior y lo
///    expone en `MediaQueryData.padding.bottom` y `viewPadding.bottom` para las listas hijas.
/// 2. Para qué sirve: Permite que el contenido scrolleable fluya hasta el borde físico
///    inferior de la pantalla por detrás del cristal Liquid Glass, evitando cortes horizontales.
/// 3. Cómo funciona: Reemplaza el antiguo `Padding(bottom)` externo (que guillotina las listas)
///    por un `MediaQuery` heredado protegido con `_ConsumedDockSpace` para no duplicar reservas.
/// 4. Entradas y salidas: Recibe [child], [hasFloatingBar] y [slotId]; retorna el subárbol.
/// 5. Dependencias: Riverpod ([nanoNavModeProvider]) y constantes [kNanoInitialDockHeight].
/// 6. Estado modificado: Ninguno (ConsumerWidget sin estado mutable).
/// 7. Errores controlados: Anula la reserva cuando el teclado virtual está visible.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (coordinador de insets del dock).
class NanoShellBarScope extends ConsumerWidget {
  const NanoShellBarScope({
    super.key,
    required this.child,
    this.hasFloatingBar = true,
    this.slotId,
  });

  final Widget child;
  final bool hasFloatingBar;
  final String? slotId;

  /// Marca si el layout padre (NanoDockViewport) ya reservó físicamente el alto del dock.
  /// Mantiene siempre el mismo tipo de ancestro para no desmontar subárboles al abrir el teclado.
  static Widget consumed({required Widget child, bool consumed = true}) =>
      _ConsumedDockSpace(consumed: consumed, child: child);

  /// Indica si un ancestro ya reservó o consumió el espacio inferior del dock.
  static bool isConsumed(BuildContext context) =>
      _ConsumedDockSpace.maybeOf(context);

  /// Propaga la reserva inferior en `MediaQuery` manteniendo el área de pintado a pantalla completa.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasFloatingBar) return child;
    final alreadyConsumed = _ConsumedDockSpace.maybeOf(context);
    final media = MediaQuery.of(context);
    if (alreadyConsumed) {
      return _ConsumedDockSpace(
        consumed: true,
        child: MediaQuery(data: media, child: child),
      );
    }
    final bottomBar = ref.watch(
      nanoNavModeProvider.select((s) => s.isBottomBarMode),
    );
    final view = View.of(context);
    final keyboard = media.viewInsets.bottom > 0 || view.viewInsets.bottom > 0;
    final safeBottom = view.viewPadding.bottom / view.devicePixelRatio;
    final bottom = keyboard
        ? 0.0
        : math.max(
            media.padding.bottom,
            bottomBar ? kNanoInitialDockHeight + 16 + safeBottom : safeBottom,
          );
    return _ConsumedDockSpace(
      consumed: true,
      child: MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(bottom: bottom),
          viewPadding: media.viewPadding.copyWith(bottom: bottom),
        ),
        child: child,
      ),
    );
  }
}

/// Marca en el árbol de widgets si la reserva inferior del dock ya fue aplicada.
class _ConsumedDockSpace extends InheritedWidget {
  const _ConsumedDockSpace({required this.consumed, required super.child});
  final bool consumed;
  static bool maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ConsumedDockSpace>()?.consumed ??
      false;
  @override
  bool updateShouldNotify(_ConsumedDockSpace oldWidget) =>
      consumed != oldWidget.consumed;
}
