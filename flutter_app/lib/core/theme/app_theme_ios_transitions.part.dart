part of 'app_theme.dart';

/// Conserva el retroceso interactivo nativo y aplica la reducción de movimiento.
class _NanoIosPageTransitionsBuilder extends CupertinoPageTransitionsBuilder {
  const _NanoIosPageTransitionsBuilder();

  /// Omite el desplazamiento de la pantalla anterior al reducir movimiento.
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return super.delegatedTransition?.call(
          context,
          animation,
          secondaryAnimation,
          allowSnapshotting,
          child,
        );
      };

  /// Mantiene el detector del borde de Cupertino durante el fundido accesible.
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!MediaQuery.disableAnimationsOf(context)) {
      return super.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    return FadeTransition(
      opacity: animation,
      child: super.buildTransitions(
        route,
        context,
        const AlwaysStoppedAnimation(1),
        const AlwaysStoppedAnimation(0),
        child,
      ),
    );
  }
}
