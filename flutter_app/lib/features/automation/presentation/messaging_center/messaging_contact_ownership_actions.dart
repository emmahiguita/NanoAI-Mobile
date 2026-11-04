import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/whatsapp_contact.dart';
import '../../personal_agent/application/conversation_ownership_store.dart';
import '../../personal_agent/domain/conversation_owner.dart';

/// Contador reactivo de versión de ownership para que las filas de contactos
/// actualicen su insignia («Activo» / «Pausado») de forma inmediata tras cambios individuales o en lote.
final contactOwnershipVersionProvider = StateProvider<int>((ref) => 0);

/// Extrae las claves de identidad válidas (`jid`, `number`, `name`) de un contacto.
Set<String> contactIdentityAliases(WhatsAppContact contact) => {
  contact.jid.trim(),
  contact.number.trim(),
  contact.name.trim(),
}..removeWhere((key) => key.isEmpty);

/// Persiste el estado de un contacto individual en una sola operación de escritura.
Future<void> setContactOwnership(
  ConversationOwnershipStore store,
  WhatsAppContact contact,
  ConversationOwner owner,
) async {
  final aliases = contactIdentityAliases(contact);
  if (aliases.isEmpty) throw StateError('Contacto sin identidad');
  if (store is SqliteConversationOwnershipStore) {
    await store.setOwnersBatch(aliases, owner);
    return;
  }
  for (final key in aliases) {
    await store.setOwner(key, owner);
  }
}

/// Persiste el estado de múltiples contactos en una única transacción atómica de SQLite.
Future<void> setContactsOwnershipBatch(
  ConversationOwnershipStore store,
  Iterable<WhatsAppContact> contacts,
  ConversationOwner owner,
) async {
  final allAliases = <String>{};
  for (final contact in contacts) {
    allAliases.addAll(contactIdentityAliases(contact));
  }
  if (allAliases.isEmpty) return;
  if (store is SqliteConversationOwnershipStore) {
    await store.setOwnersBatch(allAliases, owner);
    return;
  }
  for (final key in allAliases) {
    await store.setOwner(key, owner);
  }
}
