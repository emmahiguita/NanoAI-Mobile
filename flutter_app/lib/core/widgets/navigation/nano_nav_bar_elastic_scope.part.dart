part of 'nano_nav_bar_elastic_shell.dart';

/// Comparte el punto de toque y la deformación con la iluminación del dock.
class NanoBarElasticState {
  const NanoBarElasticState({
    this.touchUv = const Offset(0.5, 0.5),
    this.deform = 0.0,
  });

  final Offset touchUv;
  final double deform;
}

/// Publica la señal existente sin añadir callbacks a las acciones de navegación.
class NanoBarElasticScope
    extends InheritedNotifier<ValueNotifier<NanoBarElasticState>> {
  const NanoBarElasticScope({
    super.key,
    required super.notifier,
    required super.child,
  });

  /// Devuelve reposo cuando el usuario prefiere reducir el movimiento.
  static NanoBarElasticState maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NanoBarElasticScope>()
          ?.notifier
          ?.value ??
      const NanoBarElasticState();
}
