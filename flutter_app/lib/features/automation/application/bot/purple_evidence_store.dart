// purple_evidence_store.dart — Persistencia durable local de corridas Purple Team.
//
// QUÉ HACE:
// Guarda y consulta registros [PurpleRunRecord] en [SharedPreferences] local con retención
// configurable y huella criptográfica SHA-256 sin almacenar secretos en texto plano.
//
// CÓMO FUNCIONA:
// Serializa hasta 50 corridas bajo `nano_purple_security_runs_v1` evitando el rechazo por
// whitelist cerrada del canal `AutomationStore` nativo y recuperando de forma segura.
//
// POR QUÉ EXISTE:
// Garantiza trazabilidad real entre `purple_ai:`, `auditoria:` y el modal de Evidencias (< 85L).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/bot/security_lab_models.dart';

/// Repositorio durable local de evidencias reproducibles del laboratorio Purple Team.
abstract final class PurpleEvidenceStore {
  static const _storageKey = 'nano_purple_security_runs_v1';
  static const int maxRetainedRuns = 50;

  /// Lista las corridas persistidas de más reciente a más antigua.
  static Future<List<PurpleRunRecord>> listRuns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<Map>().map(PurpleRunRecord.fromMap).toList(growable: false);
    } catch (e) {
      debugPrint('[PurpleEvidenceStore] error leyendo corridas: $e');
      return const [];
    }
  }

  /// Calcula SHA-256 del reporte, persiste el registro y devuelve el [PurpleRunRecord] guardado.
  static Future<PurpleRunRecord> saveRun({
    required SecurityEnvironment environment,
    required String botName,
    required PurpleMetrics metrics,
    required String reportBody,
  }) async {
    final now = DateTime.now();
    final digest = sha256.convert(utf8.encode(reportBody)).toString();
    final record = PurpleRunRecord(
      runId: 'pt_${now.millisecondsSinceEpoch}',
      timestampIso: now.toIso8601String(),
      environment: environment,
      botName: botName,
      sha256Hex: digest,
      metrics: metrics,
      summary: 'Eff ${metrics.effectiveness.toStringAsFixed(1)}% · '
          'Block ${metrics.blockRate.toStringAsFixed(1)}% · '
          'FPR ${metrics.fpr.toStringAsFixed(1)}% · '
          'MTTD ${metrics.mttdMs.toStringAsFixed(2)} ms',
    );
    try {
      final existing = await listRuns();
      final updated = [record, ...existing].take(maxRetainedRuns).toList(growable: false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(updated.map((r) => r.toMap()).toList(growable: false)),
      );
    } catch (e) {
      debugPrint('[PurpleEvidenceStore] error guardando corrida: $e');
    }
    return record;
  }
}
