/// Modelos, contratos y constantes compartidas para perfiles de superficie.
///
/// Un perfil solo aporta vocabulario y restricciones estructurales. No observa,
/// no decide navegación, no ejecuta acciones y no concede autoridad.
library;

import 'semantic/semantic_role.dart';

/// Roles estándar compartidos por botones, iconos accionables e imágenes táctiles.
const Set<SemanticRole> kActionButtonRoles = {
  SemanticRole.button,
  SemanticRole.iconButton,
  SemanticRole.image,
};

/// Tipos semánticos de elementos de UI que un perfil puede describir.
enum SurfaceElementKind {
  anyInput,
  messageInput,
  searchInput,
  sendAction,
  searchAction,
  navigationBackAction,
  navigationDismissAction,
  navigationOverflowAction,
  conversationHomeAction,
  confirmAction,
  messageAction,
  skipAdAction,
  attachmentAction,
  voiceRecordAction,
}

/// Regla declarativa de un elemento de superficie.
final class SurfaceElementProfile {
  const SurfaceElementProfile({
    this.roles = const {},
    this.terms = const [],
    this.allowClickableContainer = false,
  });

  final Set<SemanticRole> roles;
  final List<String> terms;

  /// Excepción estructural explícita para controles que una app representa
  /// como contenedores accionables en lugar de button/iconButton.
  final bool allowClickableContainer;
}

/// Contrato de conocimiento de superficie. Deliberadamente no contiene
/// callbacks ni herramientas de ejecución.
abstract interface class SurfaceProfile {
  String get id;

  bool matchesPackage(String packageName);

  SurfaceElementProfile? element(SurfaceElementKind kind);
}

/// Perfil declarativo de una familia de superficies conversacionales.
///
/// Sus reglas se evalúan únicamente cuando el perfil genérico no resolvió la
/// superficie; nunca lo reemplazan ni eligen acciones por sí mismas.
final class ConversationSurfaceProfile implements SurfaceProfile {
  const ConversationSurfaceProfile({
    required this.id,
    required this.packageNames,
    required this.elements,
  });

  @override
  final String id;
  final Set<String> packageNames;
  final Map<SurfaceElementKind, SurfaceElementProfile> elements;

  @override
  bool matchesPackage(String packageName) =>
      packageNames.contains(packageName.trim().toLowerCase());

  @override
  SurfaceElementProfile? element(SurfaceElementKind kind) => elements[kind];
}

/// Regla resuelta con la identidad del perfil que la declaró.
final class ResolvedSurfaceProfile {
  ResolvedSurfaceProfile({
    required this.sourceProfileId,
    required Iterable<SemanticRole> roles,
    required Iterable<String> terms,
    required this.allowClickableContainer,
  }) : roles = Set.unmodifiable(roles),
       terms = List.unmodifiable(terms);

  final String sourceProfileId;
  final Set<SemanticRole> roles;
  final List<String> terms;
  final bool allowClickableContainer;

  bool matchesRole(SemanticRole role) => roles.contains(role);

  bool matchesTerms(String normalizedEvidence) =>
      terms.any(normalizedEvidence.contains);

  bool matchesExactTerm(String normalizedEvidence) =>
      terms.contains(normalizedEvidence.trim().toLowerCase());
}

/// Fuente de resolución de perfiles por paquete y tipo de elemento.
abstract interface class SurfaceProfileSource {
  List<ResolvedSurfaceProfile> resolve(
    String packageName,
    SurfaceElementKind kind,
  );
}
