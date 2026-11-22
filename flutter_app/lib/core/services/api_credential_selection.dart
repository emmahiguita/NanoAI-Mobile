import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'api_provider_service.dart';

/// Identifica una clave en pantalla mediante una huella y un sufijo enmascarado.
/// La credencial completa permanece en el almacén seguro.
final class ApiCredentialBadge {
  const ApiCredentialBadge._(this.id, this.label);

  final String id;
  final String label;

  /// Distingue claves con el mismo sufijo sin incluirlas en el estado visual.
  static List<ApiCredentialBadge> describe(List<String> keys) => [
    for (final (index, key) in keys.indexed)
      ApiCredentialBadge._(
        _fingerprint(key),
        'Clave ${index + 1} · ••••${key.length > 4 ? key.substring(key.length - 4) : ''}',
      ),
  ];

  /// Resuelve una selección previa por identidad y detecta cambios del almacén.
  static String? resolve(List<String> keys, String? id) {
    if (id == null) return keys.firstOrNull;
    return keys.where((key) => _fingerprint(key) == id).firstOrNull;
  }

  /// Coloca primero la clave elegida, que es la que lee el chat existente.
  /// Las claves nuevas se añaden al conjunto del mismo destino.
  static List<String> forActivation({
    required List<String> saved,
    required List<String> entered,
    required String? selectedId,
  }) {
    final selected = entered.firstOrNull ?? resolve(saved, selectedId);
    if (selected == null) {
      throw const ApiProviderException(
        'Selecciona o añade una clave para esta API.',
      );
    }
    return {selected, ...entered, ...saved}.toList();
  }

  static String _fingerprint(String key) =>
      sha256.convert(utf8.encode(key)).toString();
}

/// Configuración guardada y credenciales identificables sin revelar sus valores.
typedef ApiProviderConnection = ({
  ApiProviderConfig config,
  List<ApiCredentialBadge> credentials,
});

/// Consulta el mismo orden seguro que utiliza el cliente de generación.
Future<ApiProviderConnection> describeApiConnection(
  ApiProviderSettingsStore store,
  ApiProviderConfig config,
) async => (
  config: config,
  credentials: ApiCredentialBadge.describe(
    await store.readApiKeys(config.provider),
  ),
);
