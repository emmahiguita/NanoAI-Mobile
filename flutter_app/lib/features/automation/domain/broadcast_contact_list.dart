import 'dart:convert';

/// QUÉ HACE: Modelo de lista segmentada de contactos para difusión organizada.
///
/// CÓMO FUNCIONA:
/// - Almacena un nombre de segmento (ej. "Clientes VIP"), su lista de destinatarios
///   y marcas de tiempo de creación/actualización.
/// - Provee serialización JSON segura para persistencia en SharedPreferences.
///
/// POR QUÉ:
/// - Permite organizar envíos masivos por grupos temáticos sin re-seleccionar
///   contactos manualmente cada vez (< 65 líneas).
class BroadcastContactList {
  const BroadcastContactList({
    required this.id,
    required this.name,
    required this.recipients,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final List<String> recipients;
  final DateTime createdAt;
  final DateTime updatedAt;

  BroadcastContactList copyWith({
    String? name,
    List<String>? recipients,
    DateTime? updatedAt,
  }) => BroadcastContactList(
    id: id,
    name: name ?? this.name,
    recipients: recipients ?? this.recipients,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'recipients': recipients,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  String toJson() => jsonEncode(toMap());

  factory BroadcastContactList.fromJson(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final rawRecipients = map['recipients'] as List<dynamic>? ?? const [];
    return BroadcastContactList(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? 'Lista sin nombre',
      recipients: rawRecipients.map((e) => e.toString()).toList(),
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
