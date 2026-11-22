/// T2.0 — SurfaceResolvers: resuelven superficies UI reales (input editable y
/// botón de acción) desde el ScreenGraph, devolviendo un selector grounded.
///
/// Archivo barril para conservar compatibilidad de imports mientras cada
/// resolvedor vive en su módulo de responsabilidad única (< 200 líneas).
library;

export 'action_surface_resolver.dart';
export 'entity_action_surface_resolver.dart';
export 'entity_input_surface_resolver.dart';
export 'input_surface_resolver.dart';
export 'surface_resolver_types.dart';
