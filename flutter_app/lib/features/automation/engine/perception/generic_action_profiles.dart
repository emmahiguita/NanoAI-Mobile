/// Vocabulario genérico para acciones táctiles y navegación en UI Android.
library;

import 'semantic/semantic_role.dart';
import 'surface_profile_models.dart';

/// Reglas universales para botones de envío, búsqueda, navegación y multimedia.
const Map<SurfaceElementKind, SurfaceElementProfile> kGenericActionProfiles = {
  SurfaceElementKind.sendAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'enviar',
      'send',
      'enviar mensaje',
      'send message',
      'enviar ahora',
      'send now',
    ],
  ),
  SurfaceElementKind.searchAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'buscar', 'search', 'busca', 'busqueda', 'búsqueda', 'find',
      'buscar en', 'search in', 'search icon', 'buscar en youtube',
      'search youtube', 'search on youtube', 'youtube search',
      'search videos', 'buscar videos', 'lupa', 'magnifier',
      'magnifying glass', 'lens',
    ],
  ),
  SurfaceElementKind.navigationBackAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'atrás', 'atras', 'volver', 'navegar hacia arriba', 'back',
      'navigate up', 'up navigation', 'regresar', 'retroceder',
      'navigate back', 'go back', 'navigate up button', 'flecha atrás',
      'flecha hacia atrás', 'arrow back', 'back arrow', 'back button',
    ],
  ),
  SurfaceElementKind.navigationDismissAction: SurfaceElementProfile(
    roles: {...kActionButtonRoles, SemanticRole.menuItem},
    terms: [
      'cerrar', 'cancelar', 'descartar', 'close', 'cancel', 'dismiss',
      'quitar', 'remove overlay',
    ],
  ),
  SurfaceElementKind.navigationOverflowAction: SurfaceElementProfile(
    roles: {...kActionButtonRoles, SemanticRole.menuItem},
    terms: [
      'más opciones', 'mas opciones', 'more options', 'menú', 'menu',
      'opciones', 'options', 'ver más', 'see more',
    ],
  ),
  SurfaceElementKind.conversationHomeAction: SurfaceElementProfile(
    roles: {
      ...kActionButtonRoles,
      SemanticRole.tab,
      SemanticRole.menuItem,
      SemanticRole.text,
    },
    terms: [
      'chats', 'mensajes', 'conversaciones', 'messages', 'conversations',
      'chat', 'conversación', 'conversacion', 'inbox', 'bandeja de entrada',
      'lista de chats', 'chat list', 'mensajes directos', 'direct messages',
      'dm',
    ],
  ),
  SurfaceElementKind.confirmAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'siguiente', 'next', 'continuar', 'continue', 'hecho', 'done',
      'confirmar', 'confirm', 'listo', 'ok', 'aceptar', 'accept',
      'aplicar', 'apply', 'adelante', 'proceed', 'avanzar', 'finalizar',
      'finish',
    ],
  ),
  SurfaceElementKind.messageAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'mensaje', 'message', 'enviar mensaje', 'send message', 'chat',
      'text', 'texto', 'sms', 'write message', 'escribir mensaje',
      'iniciar chat', 'start chat', 'burbuja de chat', 'chat bubble',
      'nuevo mensaje', 'new message',
    ],
  ),
  SurfaceElementKind.skipAdAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'saltar anuncio', 'skip ad', 'omitir anuncio', 'skip ads',
      'saltar', 'skip', 'anuncio', 'ad', 'advertisement', 'youtube ads',
    ],
  ),
  SurfaceElementKind.attachmentAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'adjuntar', 'attach', 'clip', 'archivo', 'attachment', 'foto',
      'galería', 'galeria', 'camera', 'cámara', 'camara', 'documento',
    ],
    allowClickableContainer: true,
  ),
  SurfaceElementKind.voiceRecordAction: SurfaceElementProfile(
    roles: kActionButtonRoles,
    terms: [
      'grabar', 'audio', 'micrófono', 'microfono', 'voice', 'record',
      'mensaje de voz', 'voice message',
    ],
  ),
};
