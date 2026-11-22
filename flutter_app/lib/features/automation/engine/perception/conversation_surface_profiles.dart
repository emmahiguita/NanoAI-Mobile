/// Catálogo de perfiles conversacionales por aplicación y registro de resolución.
library;

import '../messaging/messaging_package.dart';
import 'generic_surface_profile.dart';
import 'semantic/semantic_role.dart';
import 'surface_profile_models.dart';

const List<ConversationSurfaceProfile> _applicationProfiles = [
  ConversationSurfaceProfile(
    id: 'whatsapp-conversation',
    packageNames: {
      MessagingPackage.whatsapp,
      MessagingPackage.whatsappBusiness,
    },
    elements: {
      SurfaceElementKind.messageInput: SurfaceElementProfile(
        roles: {SemanticRole.textField},
        terms: ['escribe un mensaje', 'type a message'],
      ),
      SurfaceElementKind.searchInput: SurfaceElementProfile(
        roles: {SemanticRole.searchField},
        terms: ['buscar', 'search'],
      ),
      SurfaceElementKind.sendAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['enviar mensaje', 'send message'],
      ),
      SurfaceElementKind.searchAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['buscar', 'search'],
        allowClickableContainer: true,
      ),
      SurfaceElementKind.navigationBackAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['atrás', 'atras', 'volver', 'navegar hacia arriba', 'back'],
      ),
      SurfaceElementKind.navigationDismissAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['cerrar', 'cancelar', 'close', 'cancel'],
      ),
      SurfaceElementKind.navigationOverflowAction: SurfaceElementProfile(
        roles: {
          SemanticRole.button,
          SemanticRole.iconButton,
          SemanticRole.menuItem,
        },
        terms: ['más opciones', 'mas opciones', 'more options'],
      ),
      SurfaceElementKind.conversationHomeAction: SurfaceElementProfile(
        roles: {SemanticRole.tab, SemanticRole.button, SemanticRole.text},
        terms: ['chats'],
      ),
    },
  ),
  ConversationSurfaceProfile(
    id: 'telegram-conversation',
    packageNames: {MessagingPackage.telegram, MessagingPackage.telegramOrg},
    elements: {
      SurfaceElementKind.messageInput: SurfaceElementProfile(
        roles: {SemanticRole.textField},
        terms: ['mensaje', 'message', 'escribe un mensaje', 'type a message'],
      ),
      SurfaceElementKind.searchInput: SurfaceElementProfile(
        roles: {SemanticRole.searchField},
        terms: ['buscar', 'search'],
      ),
      SurfaceElementKind.sendAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['enviar', 'send', 'enviar mensaje'],
      ),
      SurfaceElementKind.navigationBackAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['atrás', 'atras', 'volver', 'back'],
      ),
      SurfaceElementKind.conversationHomeAction: SurfaceElementProfile(
        roles: {SemanticRole.tab, SemanticRole.button, SemanticRole.text},
        terms: ['chats', 'mensajes'],
      ),
    },
  ),
  ConversationSurfaceProfile(
    id: 'messages-conversation',
    packageNames: {
      MessagingPackage.googleMessages,
      MessagingPackage.androidMms,
      MessagingPackage.samsungMessages,
    },
    elements: {
      SurfaceElementKind.messageInput: SurfaceElementProfile(
        roles: {SemanticRole.textField},
        terms: [
          'mensaje de texto',
          'text message',
          'escribe un mensaje',
          'chat',
        ],
      ),
      SurfaceElementKind.sendAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['enviar sms', 'send sms', 'enviar', 'send'],
      ),
      SurfaceElementKind.navigationBackAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['atrás', 'atras', 'volver', 'navegar hacia arriba', 'back'],
      ),
    },
  ),
  ConversationSurfaceProfile(
    id: 'instagram-conversation',
    packageNames: {MessagingPackage.instagram},
    elements: {
      SurfaceElementKind.messageInput: SurfaceElementProfile(
        roles: {SemanticRole.textField},
        terms: ['enviar mensaje', 'message...', 'escribe un mensaje'],
      ),
      SurfaceElementKind.sendAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['enviar', 'send'],
      ),
      SurfaceElementKind.navigationBackAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['atrás', 'atras', 'volver', 'back'],
      ),
    },
  ),
  ConversationSurfaceProfile(
    id: 'signal-conversation',
    packageNames: {MessagingPackage.signal},
    elements: {
      SurfaceElementKind.messageInput: SurfaceElementProfile(
        roles: {SemanticRole.textField},
        terms: ['mensaje de signal', 'signal message', 'escribe un mensaje'],
      ),
      SurfaceElementKind.sendAction: SurfaceElementProfile(
        roles: kActionButtonRoles,
        terms: ['enviar', 'send'],
      ),
    },
  ),
];

/// Catálogo mínimo de producción. Mantiene el orden GenericProfile → perfil
/// específico y combina únicamente datos declarativos.
final class SurfaceProfileRegistry implements SurfaceProfileSource {
  const SurfaceProfileRegistry();

  static const _generic = GenericSurfaceProfile();

  @override
  List<ResolvedSurfaceProfile> resolve(
    String packageName,
    SurfaceElementKind kind,
  ) {
    final normalizedPackage = packageName.trim().toLowerCase();
    final resolved = <ResolvedSurfaceProfile>[];
    void addFrom(SurfaceProfile profile) {
      final element = profile.element(kind);
      if (element == null) return;
      resolved.add(
        ResolvedSurfaceProfile(
          sourceProfileId: profile.id,
          roles: element.roles,
          terms: element.terms,
          allowClickableContainer: element.allowClickableContainer,
        ),
      );
    }

    addFrom(_generic);
    for (final profile in _applicationProfiles) {
      if (profile.matchesPackage(normalizedPackage)) {
        addFrom(profile);
      }
    }
    return List.unmodifiable(resolved);
  }
}
