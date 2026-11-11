import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/nano_motion.dart';
import '../theme/nano_transitions.dart';

/// Asigna una identidad estable a cada página y habilita el gesto de borde en iOS.
Page<void> nanoRoutePage(
  GoRouterState state,
  Widget child, {
  bool expressiveSlide = false,
}) {
  final surface = Material(type: MaterialType.transparency, child: child);
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    // MaterialPage usa el builder Cupertino del tema sin cambiar las vistas.
    return MaterialPage<void>(key: state.pageKey, child: surface);
  }
  final duration = expressiveSlide
      ? NanoMotionDurations.standard
      : NanoMotionDurations.navigation;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (_, animation, secondaryAnimation, child) =>
        expressiveSlide
        ? NanoExpressiveSlideTransition(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          )
        : NanoGlassMorphTransition(
            animation: animation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          ),
    child: surface,
  );
}
