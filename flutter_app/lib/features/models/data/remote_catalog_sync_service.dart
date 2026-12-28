/// Sincronización opcional del catálogo de modelos desde un JSON remoto.
///
/// QUÉ HACE: descarga, valida y cachea en disco nuevas entradas `LmCatalogEntry`
/// desde la URL configurada por el usuario o la plataforma (`nanoai_remote_catalog_url`),
/// fusionándolas sin duplicar con el catálogo embebido.
/// CÓMO FUNCIONA: exige HTTPS, formato compatible (`.gguf`/`.litertlm`), SHA-256 válido
/// (64 hex) y tamaños positivos antes de persistir el caché en `SharedPreferences`.
/// POR QUÉ EXISTE: permite publicar modelos nuevos sin recompilar el APK ni crear un
/// segundo catálogo paralelo (< 140 líneas, SRP).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:nanoai/core/models/catalog_models.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class RemoteCatalogSyncService {
  static const String urlPrefKey = 'nanoai_remote_catalog_url';
  static const String cachePrefKey = 'nanoai_remote_catalog_cache_v1';
  static final RegExp _sha256Re = RegExp(r'^[a-fA-F0-9]{64}$');

  static Future<String?> readConfiguredUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(urlPrefKey)?.trim() ?? '';
    return raw.isEmpty ? null : raw;
  }

  static Future<void> saveConfiguredUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final prefs = await SharedPreferences.getInstance();
    if (trimmed.isEmpty) {
      await prefs.remove(urlPrefKey);
      await prefs.remove(cachePrefKey);
      return;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('La URL del catálogo debe empezar por https://');
    }
    await prefs.setString(urlPrefKey, trimmed);
  }

  /// Descarga y valida el JSON remoto si hay URL configurada; conserva el caché previo si falla.
  static Future<({bool synced, int count, String? error})> syncIfConfigured({
    http.Client? client,
  }) async {
    final url = await readConfiguredUrl();
    if (url == null) return (synced: false, count: 0, error: null);
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return (synced: false, count: 0, error: 'HTTP ${res.statusCode}');
      }
      final entries = parseValidEntries(res.body);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cachePrefKey, res.body);
      return (synced: true, count: entries.length, error: null);
    } catch (e) {
      debugPrint('[remote_catalog] sync failed: $e');
      return (synced: false, count: 0, error: '$e');
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// Carga entradas remotas previamente validadas desde caché local.
  static Future<List<LmCatalogEntry>> loadCachedEntries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final body = prefs.getString(cachePrefKey);
      if (body == null || body.isEmpty) return const [];
      return parseValidEntries(body);
    } catch (_) {
      return const [];
    }
  }

  /// Parsea y valida un JSON (`{"models":[...]}` o `[...]`) descartando entradas inseguras.
  static List<LmCatalogEntry> parseValidEntries(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final list = decoded is List
        ? decoded
        : (decoded is Map && decoded['models'] is List ? decoded['models'] as List : const []);
    final out = <LmCatalogEntry>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final name = '${raw['name'] ?? ''}'.trim();
      final file = '${raw['file'] ?? ''}'.trim();
      final url = '${raw['url'] ?? ''}'.trim();
      final sha = '${raw['sha256'] ?? ''}'.trim().toLowerCase();
      final sizeGb = (raw['sizeGb'] as num?)?.toDouble() ?? 0.0;
      final ramGb = (raw['ramGb'] as num?)?.toDouble() ?? 0.0;
      final lowerFile = file.toLowerCase();
      final uri = Uri.tryParse(url);
      if (name.isEmpty ||
          file.isEmpty ||
          uri == null ||
          uri.scheme != 'https' ||
          !_sha256Re.hasMatch(sha) ||
          sizeGb <= 0 ||
          ramGb <= 0 ||
          !(lowerFile.endsWith('.gguf') || lowerFile.endsWith('.litertlm'))) {
        continue;
      }
      final backend = lowerFile.endsWith('.litertlm')
          ? ModelBackendType.litertlm
          : ModelBackendType.gguf;
      final template = switch ('${raw['template'] ?? 'qwen'}'.toLowerCase()) {
        'gemma' => ChatTemplate.gemma,
        'llama' => ChatTemplate.llama,
        'mistral' => ChatTemplate.mistral,
        'deepseek' => ChatTemplate.deepseek,
        _ => ChatTemplate.qwen,
      };
      out.add(
        LmCatalogEntry(
          name,
          '${raw['params'] ?? '?'}',
          '${raw['quant'] ?? (backend == ModelBackendType.litertlm ? 'INT4' : 'Q4_K_M')}',
          sizeGb,
          ramGb,
          file,
          url,
          sha,
          template: template,
          tier: ramGb <= 1.8 ? ModelTier.interactive : ModelTier.deep,
          backendType: backend,
        ),
      );
    }
    return out;
  }
}
