// broadcast_history_record.dart
//
// QUÉ HACE:
// Modela el registro inmutable de una campaña o prueba de difusión de WhatsApp.
// Agrupa fecha, mensaje, titular, destinatarios seleccionados, adjunto y resultados.
//
// CÓMO FUNCIONA:
// - Provee serialización JSON pura para persistencia en SharedPreferences / SQLite.
// - Discrimina estados semánticos ('completed', 'partial', 'failed').
//
// POR QUÉ:
// Aplica SRP de Clean Architecture, separando el modelo de datos del almacenamiento y la UI (< 80 líneas).

import 'dart:convert';

class BroadcastHistoryRecord {
  const BroadcastHistoryRecord({
    required this.id,
    required this.createdAt,
    required this.text,
    this.headline = '',
    this.recipients = const [],
    this.filePath,
    this.status = 'completed',
    this.outcomes = const [],
  });

  final String id;
  final DateTime createdAt;
  final String text;
  final String headline;
  final List<String> recipients;
  final String? filePath;
  final String status;
  final List<Map<String, dynamic>> outcomes;

  bool get isCompleted => status == 'completed';
  bool get isPartial => status == 'partial';
  bool get isFailed => status == 'failed';

  Map<String, dynamic> toMap() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'text': text,
    'headline': headline,
    'recipients': recipients,
    'filePath': filePath,
    'status': status,
    'outcomes': outcomes,
  };

  factory BroadcastHistoryRecord.fromMap(Map<dynamic, dynamic> map) {
    return BroadcastHistoryRecord(
      id: map['id']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      text: map['text']?.toString() ?? '',
      headline: map['headline']?.toString() ?? '',
      recipients:
          (map['recipients'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      filePath: map['filePath']?.toString(),
      status: map['status']?.toString() ?? 'completed',
      outcomes:
          (map['outcomes'] as List<dynamic>?)
              ?.whereType<Map<dynamic, dynamic>>()
              .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
              .toList() ??
          const [],
    );
  }

  String toJson() => jsonEncode(toMap());

  factory BroadcastHistoryRecord.fromJson(String source) =>
      BroadcastHistoryRecord.fromMap(
        jsonDecode(source) as Map<dynamic, dynamic>,
      );
}
