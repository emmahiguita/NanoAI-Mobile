/// Perfil universal que combina entradas y acciones genéricas.
library;

import 'generic_action_profiles.dart';
import 'generic_input_profiles.dart';
import 'surface_profile_models.dart';

/// Semántica universal evaluada siempre antes de cualquier especialización.
final class GenericSurfaceProfile implements SurfaceProfile {
  const GenericSurfaceProfile();

  @override
  String get id => 'generic';

  @override
  bool matchesPackage(String packageName) => true;

  @override
  SurfaceElementProfile? element(SurfaceElementKind kind) =>
      kGenericInputProfiles[kind] ?? kGenericActionProfiles[kind];
}
