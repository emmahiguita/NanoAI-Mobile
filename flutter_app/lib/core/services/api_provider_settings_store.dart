/// Almacén cifrado de credenciales y configuración por proveedor usando Keystore.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'api_provider_models.dart';
import 'nano_keystore_storage.dart';

/// Persiste credenciales en el almacén cifrado de plataforma junto con modelo y URL.
final class ApiProviderSettingsStore {
  static final shared = ApiProviderSettingsStore();

  ApiProviderSettingsStore({FlutterSecureStorage? storage})
    : _storage = storage ?? NanoKeystoreStorage.instance;

  static const _providerKey = 'nanoai.api.provider.v1';
  static const _configPrefix = 'nanoai.api.config.v1.';
  static const _credentialPrefix = 'nanoai.api.credential.v1.';
  static Future<void> _writeQueue = Future<void>.value();

  final FlutterSecureStorage _storage;
  Future<void>? _migration;

  /// Copia claves heredadas una sola vez manteniendo compatibilidad de rollback.
  Future<void> migrateLegacyKeys() =>
      _migration ??= _migrateLegacyKeys().catchError((Object error) {
        _migration = null;
        throw error;
      });

  Future<void> _migrateLegacyKeys() async {
    if (await _storage.read(key: 'nanoai.api.legacy_import.v1') == 'done') {
      return;
    }
    for (final provider in [ApiProviderKind.groq, ApiProviderKind.gemini]) {
      final existing = await _storage.read(key: _credentialKey(provider));
      final legacy = await _storage.read(
        key: 'nano_cloud_${provider.name}_keys',
      );
      final keys = splitApiKeys('${existing ?? ''}\n${legacy ?? ''}');
      final merged = keys.join('\n');
      if (merged.isNotEmpty &&
          merged != splitApiKeys(existing ?? '').join('\n')) {
        await _write(_credentialKey(provider), merged);
        if ((existing == null || existing.isEmpty) &&
            await _storage.read(key: _modelKey(provider)) == null) {
          await _write(
            _modelKey(provider),
            provider == ApiProviderKind.groq
                ? 'llama-3.3-70b-versatile'
                : 'gemini-2.5-flash',
          );
        }
      }
    }
    await _write('nanoai.api.legacy_import.v1', 'done');
  }

  /// Serializa escrituras y recupera duplicados de Keychain sin exponer OSStatus.
  Future<void> _write(String key, String value) {
    final next = _writeQueue.then((_) => _writeRecoveringDuplicate(key, value));
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  /// Trata -25299 como éxito idempotente o lo convierte a error legible sin borrar datos.
  Future<void> _writeRecoveringDuplicate(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (error) {
      if (error.code != '-25299') rethrow;
      final previous = await _storage.read(key: key);
      if (previous == value) return;
      throw const ApiProviderException(
        'iOS detectó un conflicto en el llavero seguro. Los datos guardados se conservaron; cierra y vuelve a abrir NanoAI antes de reintentar.',
      );
    }
  }

  /// Divide múltiples claves separadas por salto de línea, coma o punto y coma.
  static List<String> splitApiKeys(String value) => value
      .split(RegExp(r'[\n,;]+'))
      .map((key) => key.trim())
      .where((key) => key.isNotEmpty)
      .toSet()
      .toList();

  String _credentialKey(ApiProviderKind provider) =>
      '$_credentialPrefix${provider.name}';
  String _modelKey(ApiProviderKind provider) =>
      '$_configPrefix${provider.name}.model';
  String _baseUrlKey(ApiProviderKind provider) =>
      '$_configPrefix${provider.name}.base_url';

  /// Carga el proveedor activo y su configuración completa.
  Future<ApiProviderConfig> load() async {
    await migrateLegacyKeys();
    final savedProvider = await _storage.read(key: _providerKey);
    final provider = ApiProviderKind.values.firstWhere(
      (candidate) => candidate.name == savedProvider,
      orElse: () => ApiProviderKind.local,
    );
    return loadForProvider(provider);
  }

  /// Carga la configuración guardada (o valores por defecto) para [provider].
  Future<ApiProviderConfig> loadForProvider(ApiProviderKind provider) async {
    await migrateLegacyKeys();
    final savedModel = await _storage.read(key: _modelKey(provider));
    final savedBaseUrl = await _storage.read(key: _baseUrlKey(provider));
    final key = provider == ApiProviderKind.local
        ? null
        : await readApiKey(provider);
    return ApiProviderConfig(
      provider: provider,
      model: savedModel ?? provider.defaultModel,
      baseUrl: savedBaseUrl ?? provider.defaultBaseUrl,
      hasApiKey: key?.trim().isNotEmpty ?? false,
    );
  }

  /// Guarda proveedor activo, modelo, endpoint y (si se provee) claves cifradas.
  Future<void> save(ApiProviderConfig config, {String? apiKey}) async {
    await migrateLegacyKeys();
    await _write(_providerKey, config.provider.name);
    await _write(_modelKey(config.provider), config.model.trim());
    await _write(_baseUrlKey(config.provider), config.baseUrl.trim());
    final trimmedKey = apiKey?.trim();
    if (config.provider != ApiProviderKind.local &&
        trimmedKey != null &&
        trimmedKey.isNotEmpty) {
      await _write(
        _credentialKey(config.provider),
        splitApiKeys(trimmedKey).join('\n'),
      );
    }
  }

  Future<String?> readApiKey(ApiProviderKind provider) async {
    final keys = await readApiKeys(provider);
    return keys.firstOrNull;
  }

  Future<List<String>> readApiKeys(ApiProviderKind provider) async {
    if (provider == ApiProviderKind.local) return [];
    await migrateLegacyKeys();
    return splitApiKeys(
      await _storage.read(key: _credentialKey(provider)) ?? '',
    );
  }

  Future<void> deleteApiKey(ApiProviderKind provider) async {
    await migrateLegacyKeys();
    await _storage.delete(key: _credentialKey(provider));
  }
}
