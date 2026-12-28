/// Resolución unificada de contactos con desambiguación explícita por voz.
///
/// QUÉ HACE: consulta los contactos reales del dispositivo (`ContactsContract`)
/// y clasifica cualquier consulta en resuelta, ambigua (con candidatos) o ausente.
/// CÓMO FUNCIONA: aplica coincidencia exacta, por número o parcial filtrada con
/// `ContactMatcher`, consolidando teléfonos duplicados sin adivinar homónimos.
/// POR QUÉ EXISTE: evita que un envío por voz elija a ciegas entre dos personas
/// con el mismo nombre (ej. dos "Carlos") y expone candidatos para preguntar.
library;

import '../../../application/whatsapp_contacts_provider.dart';
import '../../../domain/whatsapp_contact.dart';
import '../../planning/contact_matcher.dart';
import 'voice_contact_alias_store.dart';

/// Resultado sellado de resolución de contactos.
sealed class ContactResolutionResult {
  const ContactResolutionResult();
}

final class ContactResolved extends ContactResolutionResult {
  const ContactResolved(this.contact);
  final WhatsAppContact contact;
}

final class ContactAmbiguous extends ContactResolutionResult {
  const ContactAmbiguous(this.candidates);
  final List<WhatsAppContact> candidates;
}

final class ContactNotFound extends ContactResolutionResult {
  const ContactNotFound(this.query);
  final String query;
}

/// Resuelve destinatarios reales sin inventar identidades ni elegir al azar.
class UnifiedContactResolver {
  UnifiedContactResolver({WhatsAppContactsService? contacts})
    : _contacts = contacts ?? WhatsAppContactsService();

  final WhatsAppContactsService _contacts;
  List<WhatsAppContact>? _cachedContacts;
  DateTime? _cachedAt;
  final Map<String, WhatsAppContact> _aliases = <String, WhatsAppContact>{};
  bool _aliasesLoaded = false;

  static const _cacheTtl = Duration(seconds: 45);

  /// Nombres ya cacheados o de alias (sin lanzar consulta de permisos ni canales).
  List<String> get cachedContactNames => [
    for (final c in _cachedContacts ?? const <WhatsAppContact>[]) c.name,
    for (final c in _aliases.values) c.name,
  ];

  /// Registra un alias en sesión y lo persiste para futuras órdenes por voz.
  void registerAlias(String alias, WhatsAppContact contact) {
    final key = ContactMatcher.normalize(alias);
    if (key.isEmpty) return;
    _aliases[key] = contact;
    VoiceContactAliasStore.save(_aliases);
  }

  /// Indica si el usuario concedió permiso de lectura de agenda (`READ_CONTACTS`).
  Future<bool> hasPermission() => _contacts.hasPermission();

  /// Limpia la caché de agenda en memoria.
  void invalidateCache() {
    _cachedContacts = null;
    _cachedAt = null;
  }

  Future<List<WhatsAppContact>> _loadContacts() async {
    final now = DateTime.now();
    if (_cachedContacts != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < _cacheTtl) {
      return _cachedContacts!;
    }
    if (!await _contacts.hasPermission()) {
      await _contacts.requestPermission();
    }
    final list = await _contacts.getContacts();
    if (list.isNotEmpty) {
      _cachedContacts = list;
      _cachedAt = now;
    }
    return list;
  }

  static const Set<String> _genericTerms = {
    'destinatario', 'contacto', 'contacto de whatsapp',
    'contacto de telegram', 'contactos', 'alguien',
  };

  /// Busca [query] en la agenda y devuelve coincidencia única o lista ambigua.
  Future<ContactResolutionResult> resolve(String query) async {
    final clean = query
        .trim()
        .replaceFirst(
          RegExp(r'^(?:(?:este|el|al)\s+)?n[uú]mero\s+', caseSensitive: false),
          '',
        )
        .trim();
    final lower = clean.toLowerCase();
    if (clean.isEmpty || _genericTerms.contains(lower)) {
      return ContactNotFound(query);
    }

    // Username explícito de Telegram (`@usuario`).
    if (RegExp(r'^@[a-zA-Z0-9_]{4,}$').hasMatch(clean)) {
      return ContactResolved(
        WhatsAppContact(
          id: clean,
          name: clean,
          number: clean,
          jid: '',
          isBusiness: false,
          verificationSource: 'explicit_username',
          isWhatsAppVerified: false,
        ),
      );
    }

    // Alias confirmado en sesión o persistido en disco.
    if (!_aliasesLoaded) {
      _aliasesLoaded = true;
      _aliases.addAll(await VoiceContactAliasStore.load());
    }
    final aliasHit = _aliases[ContactMatcher.normalize(clean)];
    if (aliasHit != null) return ContactResolved(aliasHit);

    final all = await _loadContacts();

    // Número telefónico explícito.
    final digits = clean.replaceAll(RegExp(r'\D'), '');
    if (RegExp(r'^[+0-9 ().-]+$').hasMatch(clean) &&
        digits.length >= 7 &&
        digits.length <= 15) {
      final saved = all
          .where((c) => c.number.replaceAll(RegExp(r'\D'), '') == digits)
          .toList();
      final unique = _dedupeByNumber(saved);
      if (unique.length == 1) return ContactResolved(unique.single);
      return ContactResolved(
        WhatsAppContact(
          id: digits,
          name: clean,
          number: digits,
          jid: '',
          isBusiness: false,
          verificationSource: 'explicit_phone',
          isWhatsAppVerified: false,
        ),
      );
    }

    // 1. Coincidencia exacta normalizada.
    final normQuery = ContactMatcher.normalize(clean);
    final exact = all
        .where((c) => !c.isGroup && ContactMatcher.normalize(c.name) == normQuery)
        .toList();
    final exactUnique = _dedupeByNumber(exact);
    if (exactUnique.length == 1) return ContactResolved(exactUnique.single);
    if (exactUnique.length > 1) {
      return ContactAmbiguous(exactUnique.take(5).toList());
    }

    // 2. Coincidencia rankeada (ej. "juan da harns" -> gana claramente sobre otros "Juan").
    final ranked = ContactMatcher.rank(
      clean,
      all.where((c) => !c.isGroup).toList(),
    ).where((r) => r.score >= ContactMatcher.minAcceptableScore).toList();
    if (ranked.isEmpty) return ContactNotFound(clean);

    final uniqueRanked = _dedupeByNumber([for (final r in ranked) r.contact]);
    if (uniqueRanked.length == 1) return ContactResolved(uniqueRanked.single);

    final topScore = ranked.first.score;
    final secondScore = ranked.length > 1 ? ranked[1].score : 0;
    if (topScore >= 70 && (topScore - secondScore) >= 15) {
      return ContactResolved(ranked.first.contact);
    }
    return ContactAmbiguous(uniqueRanked.take(5).toList());
  }

  List<WhatsAppContact> _dedupeByNumber(List<WhatsAppContact> contacts) {
    final byNumber = <String, WhatsAppContact>{};
    for (final c in contacts) {
      final number = c.number.replaceAll(RegExp(r'\D'), '');
      if (number.length < 7) continue;
      final prev = byNumber[number];
      if (prev == null || (!prev.isWhatsAppVerified && c.isWhatsAppVerified)) {
        byNumber[number] = c;
      }
    }
    return byNumber.values.toList();
  }
}
