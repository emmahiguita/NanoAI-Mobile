/// Vocabulario genérico para campos de entrada (mensajería y búsqueda).
library;

import 'semantic/semantic_role.dart';
import 'surface_profile_models.dart';

/// Reglas universales para cajas de texto y barras de búsqueda.
const Map<SurfaceElementKind, SurfaceElementProfile> kGenericInputProfiles = {
  SurfaceElementKind.anyInput: SurfaceElementProfile(
    roles: {SemanticRole.textField, SemanticRole.searchField},
  ),
  SurfaceElementKind.messageInput: SurfaceElementProfile(
    roles: {SemanticRole.textField},
    terms: [
      'mensaje',
      'message',
      'escribe',
      'type',
      'compose',
      'escribe un mensaje',
      'type a message',
      'escribir mensaje',
      'write a message',
      'escribir',
      'reply',
      'responder',
      'escribe un mensaje aquí',
      'type your message',
    ],
  ),
  SurfaceElementKind.searchInput: SurfaceElementProfile(
    roles: {SemanticRole.searchField},
    terms: [
      'buscar',
      'search',
      'busca',
      'consulta',
      'find',
      'url_bar',
      'address_bar',
      'location_bar',
      'omnibox',
      'buscar en',
      'search in',
      'búsqueda',
      'busqueda',
      'buscar chats',
      'search chats',
      'buscar personas',
      'find people',
      'buscar contactos',
      'search contacts',
      'filtrar',
      'filter',
      'search or type',
      'busca o escribe',
      'buscar en youtube',
      'search youtube',
      'search on youtube',
      'youtube search',
      'buscar videos',
      'search videos',
    ],
  ),
};
