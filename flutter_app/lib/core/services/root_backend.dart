// root_backend.dart — Backend root tipado (solo builds sideload).
// QUÉ HACE: Expone estado, vecinos ARP/NDP e interfaces vía el canal nativo root.
// CÓMO FUNCIONA: MethodChannel `dev.nanoai.mobile/root`; comandos fijos, sin shell libre.
// POR QUÉ EXISTE: Tercer nivel de privilegio aislado, nunca disponible en Play Store.
library;

import 'package:flutter/services.dart';

/// Estado del backend root.
class RootStatus {
  final bool available;
  final bool isRoot;
  final String output;

  const RootStatus({
    required this.available,
    required this.isRoot,
    required this.output,
  });
}

/// Acceso tipado a capacidades root propias del dispositivo.
abstract final class RootBackend {
  static const _channel = MethodChannel('dev.nanoai.mobile/root');

  /// Consulta si `su` está disponible y si `id` confirma uid 0.
  static Future<RootStatus> status() async {
    final raw = await _call('status');
    return RootStatus(
      available: raw?['available'] == true,
      isRoot: raw?['isRoot'] == true,
      output: '${raw?['output'] ?? ''}',
    );
  }

  /// Tabla de vecinos ARP/NDP (`ip neigh show`) como root.
  static Future<String> neighbors() => _text('neighbors');

  /// Interfaces y direcciones (`ip -o addr show`) como root.
  static Future<String> interfaces() => _text('interfaces');

  /// Reporte breve del estado root para el bot.
  static Future<String> report() async {
    final state = await status();
    if (!state.available) {
      return '[root] No disponible (sin root o backend desactivado).';
    }
    final buf = StringBuffer('=== BACKEND ROOT ===\n')
      ..writeln('uid 0: ${state.isRoot ? "sí" : "no"}');
    buf.write(state.output.trim());
    return buf.toString().trim();
  }

  static Future<Map?> _call(String method) async {
    try {
      return await _channel.invokeMethod<Map>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<String> _text(String method) async {
    final raw = await _call(method);
    if (raw == null || raw['available'] != true) {
      return '[root] No disponible (sin root o backend desactivado).';
    }
    return '${raw['output'] ?? ''}'.trim();
  }
}
