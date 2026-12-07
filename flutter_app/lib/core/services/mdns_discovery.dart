// mdns_discovery.dart — Descubrimiento mDNS/DNS-SD vía NsdManager (sin root).
// QUÉ HACE: Envuelve el canal nativo `dev.nanoai.mobile/nsd` y devuelve servicios.
// CÓMO FUNCIONA: MethodChannel con timeout; el nativo usa NsdManager.
// POR QUÉ EXISTE: Inventario mDNS sin sockets en 5353 ni dependencias externas.
library;

import 'package:flutter/services.dart';

/// Servicio mDNS descubierto.
class MdnsService {
  final String name;
  final String type;

  const MdnsService({required this.name, required this.type});
}

/// Descubrimiento mDNS/DNS-SD usando la API oficial de Android.
abstract final class MdnsDiscovery {
  static const _channel = MethodChannel('dev.nanoai.mobile/nsd');

  /// Descubre servicios comunes durante [timeout]; devuelve vacío si no hay soporte.
  static Future<List<MdnsService>> discover({
    Duration timeout = const Duration(milliseconds: 2500),
    List<String>? types,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List>('discover', {
        'timeoutMs': timeout.inMilliseconds,
        if (types != null && types.isNotEmpty) 'types': types,
      });
      return [
        for (final item in raw ?? const [])
          if (item is Map)
            MdnsService(
              name: '${item['name'] ?? ''}',
              type: '${item['type'] ?? ''}',
            ),
      ];
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }
}
