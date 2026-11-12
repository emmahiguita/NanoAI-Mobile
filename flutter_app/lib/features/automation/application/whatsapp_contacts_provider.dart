import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/whatsapp_contact.dart';
import '../presentation/messaging_center/messaging_center_providers.dart'
    show messagingSearchQueryProvider;
import 'whatsapp_contacts_service.dart';

export 'whatsapp_contacts_service.dart';

/// Provider singleton del servicio de contactos de WhatsApp.
final whatsappContactsServiceProvider = Provider<WhatsAppContactsService>(
  (ref) => WhatsAppContactsService(),
);

/// Estado del permiso de contactos.
final contactsPermissionProvider = FutureProvider<bool>((ref) async {
  final service = ref.watch(whatsappContactsServiceProvider);
  return service.hasPermission();
});

/// Paquetes instalados de WhatsApp (personal y business).
final installedWhatsAppPackagesProvider = FutureProvider<Map<String, bool>>((ref) async {
  final service = ref.watch(whatsappContactsServiceProvider);
  return service.getInstalledWhatsAppPackages();
});

/// Lista completa de contactos de WhatsApp en el dispositivo.
final allWhatsAppContactsProvider = FutureProvider<List<WhatsAppContact>>((
  ref,
) async {
  final service = ref.watch(whatsappContactsServiceProvider);
  final hasPerm = await ref.watch(contactsPermissionProvider.future);
  if (!hasPerm) return const [];
  return service.getContacts();
});

/// Contactos de WhatsApp filtrados por la búsqueda activa en el Centro de Mensajería.
final filteredWhatsAppContactsProvider = Provider<List<WhatsAppContact>>((ref) {
  final contactsAsync = ref.watch(allWhatsAppContactsProvider);
  final contacts = contactsAsync.valueOrNull ?? const [];
  final query = ref.watch(messagingSearchQueryProvider).trim().toLowerCase();

  if (query.isEmpty) return contacts;

  return contacts.where((c) {
    final matchName = c.name.toLowerCase().contains(query);
    final matchNumber = c.number.contains(query);
    return matchName || matchNumber;
  }).toList();
});

/// Notifier para almacenar y recuperar los destinatarios recientes de Nano (< 8 registros).
class RecentShareContactsNotifier extends StateNotifier<List<WhatsAppContact>> {
  static const _storageKey = 'nano_recent_share_recipients_v1';

  RecentShareContactsNotifier() : super(const []) {
    _loadRecents();
  }

  Future<void> _loadRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_storageKey);
      if (rawList == null || rawList.isEmpty) return;
      final parsed = rawList
          .map((item) {
            try {
              return WhatsAppContact.fromMap(jsonDecode(item) as Map<dynamic, dynamic>);
            } catch (_) {
              return null;
            }
          })
          .whereType<WhatsAppContact>()
          .toList();
      state = parsed;
    } catch (_) {}
  }

  Future<void> rememberContact(WhatsAppContact contact) async {
    final updated = [
      contact,
      ...state.where((c) => c.number != contact.number && c.jid != contact.jid),
    ].take(8).toList();
    state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = updated.map((c) => jsonEncode(c.toMap())).toList();
      await prefs.setStringList(_storageKey, rawList);
    } catch (_) {}
  }
}

final recentShareContactsProvider =
    StateNotifierProvider<RecentShareContactsNotifier, List<WhatsAppContact>>(
  (ref) => RecentShareContactsNotifier(),
);
