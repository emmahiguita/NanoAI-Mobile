// bot_security_scope_store.dart — Control de alcance autorizado (Scope Allowlist) y Ledger SHA-256.
// QUÉ HACE: Persiste los dominios/activos autorizados para auditoría defensiva y registra cada
//   evidencia verificada con marca temporal, nota de seguridad y huella criptográfica SHA-256.
// CÓMO FUNCIONA: Usa [SharedPreferences] local para guardar la lista blanca de hosts y hasta 25
//   entradas recientes del historial de evidencias sin depender de servidores externos.
// POR QUÉ EXISTE: Aplica reglas profesionales de Rules of Engagement (alcance estricto y trazabilidad).
library;

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/bot/security_lab_models.dart';
import 'bot_scope_targets.dart';

/// Entrada inmutable de evidencia criptográfica de una auditoría ejecutada.
final class SecurityEvidenceEntry {
  final String timestampIso;
  final String botName;
  final String target;
  final String tools;
  final String grade;
  final String sha256Hex;
  final String summary;

  const SecurityEvidenceEntry({
    required this.timestampIso,
    required this.botName,
    required this.target,
    required this.tools,
    required this.grade,
    required this.sha256Hex,
    required this.summary,
  });

  Map<String, Object?> toMap() => {
    'ts': timestampIso,
    'bot': botName,
    'target': target,
    'tools': tools,
    'grade': grade,
    'sha256': sha256Hex,
    'summary': summary,
  };

  factory SecurityEvidenceEntry.fromMap(Map<dynamic, dynamic> map) =>
      SecurityEvidenceEntry(
        timestampIso: (map['ts'] ?? '').toString(),
        botName: (map['bot'] ?? '').toString(),
        target: (map['target'] ?? '').toString(),
        tools: (map['tools'] ?? '').toString(),
        grade: (map['grade'] ?? 'N/A').toString(),
        sha256Hex: (map['sha256'] ?? '').toString(),
        summary: (map['summary'] ?? '').toString(),
      );
}

/// Almacén singleton de Scope Allowlist y Ledger de Evidencias SHA-256.
final class BotSecurityScopeStore {
  BotSecurityScopeStore._();
  static final BotSecurityScopeStore instance = BotSecurityScopeStore._();

  static const _scopeKey = 'nano_sec_scope_allowlist_v1';
  static const _denyKey = 'nano_sec_scope_denylist_v1';
  static const _envKey = 'nano_sec_environment_v1';
  static const _ledgerKey = 'nano_sec_evidence_ledger_v1';
  static const _maxEntries = 25;

  /// Normaliza una URL o host a minúsculas sin esquema ni ruta.
  static String normalizeHost(String raw) => BotScopeTargets.normalize(raw);

  /// Extrae el primer host/dominio detectable de un comando o texto de auditoría.
  /// Filtra variables de shell (`$gw`) y signos de cierre (`)`, `"`, `;`) para evitar falsos hosts.
  static String? extractTargetHost(String input) =>
      BotScopeTargets.collect(input).firstOrNull;

  Future<List<String>> listScope() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_scopeKey) ?? const [];
  }

  Future<List<String>> addScopeHost(String raw) async {
    final host = normalizeHost(raw);
    if (host.isEmpty) return listScope();
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_scopeKey) ?? <String>[]).toSet()
      ..add(host);
    final sorted = current.toList()..sort();
    await prefs.setStringList(_scopeKey, sorted);
    return sorted;
  }

  Future<List<String>> removeScopeHost(String host) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_scopeKey) ?? <String>[])
        .where((h) => h != host)
        .toList();
    await prefs.setStringList(_scopeKey, current);
    return current;
  }

  Future<SecurityEnvironment> getEnvironment() async {
    final prefs = await SharedPreferences.getInstance();
    return SecurityEnvironment.fromCode(prefs.getString(_envKey));
  }

  Future<SecurityEnvironment> setEnvironment(SecurityEnvironment env) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_envKey, env.code);
    return env;
  }

  Future<List<String>> listDenyHosts() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_denyKey) ?? const [];
  }

  Future<List<String>> addDenyHost(String raw) async {
    final host = normalizeHost(raw.replaceFirst(RegExp(r'^!+'), ''));
    if (host.isEmpty) return listDenyHosts();
    final prefs = await SharedPreferences.getInstance();
    final sorted = ((prefs.getStringList(_denyKey) ?? <String>[]).toSet()..add(host)).toList()..sort();
    await prefs.setStringList(_denyKey, sorted);
    return sorted;
  }

  Future<List<String>> removeDenyHost(String host) async {
    final prefs = await SharedPreferences.getInstance();
    final next = (prefs.getStringList(_denyKey) ?? <String>[]).where((h) => h != host).toList();
    await prefs.setStringList(_denyKey, next);
    return next;
  }

  /// Verifica Deny Rules primero y luego Scope Allowlist (fail-closed).
  Future<String?> checkInputAgainstScope(String input) async {
    final targets = BotScopeTargets.collect(input);
    if (targets.isEmpty) return null;
    final denied = await listDenyHosts();
    final scope = await listScope();
    for (final host in targets) {
      if (denied.any((d) => host == d || host.endsWith('.$d'))) {
        return 'Objetivo "$host" excluido explícitamente por Deny Rule en Bot Studio.';
      }
      if (scope.isEmpty) {
        return 'Objetivo "$host" bloqueado: configura primero el Scope autorizado en Bot Studio.';
      }
      if (!scope.any((s) => host == s || host.endsWith('.$s'))) {
        return 'Objetivo "$host" fuera del Scope autorizado (${scope.join(', ')}). '
            'Agrégalo en el botón "Scope" si tienes permiso para auditarlo.';
      }
    }
    return null;
  }

  Future<List<SecurityEvidenceEntry>> listEvidence() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ledgerKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map(SecurityEvidenceEntry.fromMap)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Calcula SHA-256 de la evidencia real y la persiste en el historial local.
  Future<SecurityEvidenceEntry> recordEvidence({
    required String botName,
    required String target,
    required String tools,
    required String grade,
    required String output,
  }) async {
    final digest = sha256.convert(utf8.encode(output)).toString();
    final clipped = output.trim().replaceAll(RegExp(r'\s+'), ' ');
    final entry = SecurityEvidenceEntry(
      timestampIso: DateTime.now().toIso8601String(),
      botName: botName,
      target: target,
      tools: tools,
      grade: grade,
      sha256Hex: digest,
      summary: clipped.length <= 140
          ? clipped
          : '${clipped.substring(0, 137)}…',
    );
    final current = await listEvidence();
    final updated = [entry, ...current].take(_maxEntries).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _ledgerKey,
      jsonEncode(updated.map((e) => e.toMap()).toList()),
    );
    return entry;
  }
}
