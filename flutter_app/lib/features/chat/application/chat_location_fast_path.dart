import 'dart:async';

import '../../../core/models/chat_models.dart';
import '../../../core/services/ambient_context_service.dart';
import '../../../core/services/device_location_service.dart';
import '../domain/chat_turn_route_result.dart';

/// QUÉ HACE:
/// Resuelve consultas explícitas de ubicación actual ("¿dónde estoy?", "mi ubicación")
/// usando el GPS real del dispositivo y contexto de ciudad, disparando `NanoChatMapCard`.
///
/// CÓMO FUNCIONA:
/// Consulta `DeviceLocationService.locateOnce()` y `AmbientContextService.getOrFetchForDevice()`
/// en paralelo con timeout acotado, y construye una respuesta verificada con coordenadas y enlace Maps.
///
/// POR QUÉ EXISTE:
/// Antes la ubicación solo se consultaba en preguntas de clima; este fast path entrega
/// ubicación y mapa interactivo de forma inmediata y sin alucinaciones del LLM.
class ChatLocationFastPath {
  const ChatLocationFastPath();

  static final RegExp _locationIntentRegex = RegExp(
    r'(?:d[oó]nde\s+estoy|d[oó]nde\s+me\s+encuentro|mi\s+ubicaci[oó]n|'
    r'ubicaci[oó]n\s+actual|en\s+qu[eé]\s+ciudad\s+estoy|mis\s+coordenadas|'
    r'coordenadas\s+actuales|mapa\s+de\s+d[oó]nde\s+estoy|mu[eé]strame\s+d[oó]nde\s+estoy)',
    caseSensitive: false,
  );

  /// Indica si [text] solicita explícitamente la ubicación geográfica actual del usuario.
  static bool matches(String text) => _locationIntentRegex.hasMatch(text.trim());

  /// Ejecuta la lectura GPS real y devuelve un turno completado con tarjeta de mapa.
  Future<ChatTurnRouteResult?> tryRoute(String text) async {
    if (!matches(text)) return null;

    // Secuencial para evitar dos llamadas concurrentes a Geolocator.requestPermission().
    final fix = await DeviceLocationService.instance
        .locateOnce()
        .timeout(const Duration(seconds: 9), onTimeout: () => null);
    final ambient = await AmbientContextService.instance
        .getOrFetchForDevice()
        .timeout(const Duration(seconds: 5), onTimeout: () => null);

    if (fix == null && ambient == null) {
      return ChatTurnRouteResult.completed(
        ChatMessage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          sender: MessageSender.ai,
          text:
              'No pude obtener tu ubicación GPS en este momento. Verifica que los servicios '
              'de ubicación y el permiso de GPS estén activos para Nano en Ajustes.',
          timestamp: DateTime.now(),
          status: MessageStatus.sent,
          source: MessageSource.device,
        ),
      );
    }

    final lat = fix?.latitude;
    final lon = fix?.longitude;
    final city = ambient?.location.trim();
    final accuracy = fix != null ? ' (±${fix.accuracyMeters.round()} m)' : '';

    final buffer = StringBuffer();
    if (city != null && city.isNotEmpty) {
      buffer.writeln('Tu ubicación actual verificada es **$city**$accuracy.');
    } else {
      buffer.writeln('Tu ubicación GPS actual fue detectada$accuracy.');
    }
    if (lat != null && lon != null) {
      final latStr = lat.toStringAsFixed(5);
      final lonStr = lon.toStringAsFixed(5);
      buffer.writeln('Coordenadas: $latStr, $lonStr');
      buffer.write('https://www.google.com/maps?q=$latStr,$lonStr');
    } else if (city != null && city.isNotEmpty) {
      buffer.write('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(city)}');
    }

    return ChatTurnRouteResult.completed(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        sender: MessageSender.ai,
        text: buffer.toString().trim(),
        timestamp: DateTime.now(),
        status: MessageStatus.sent,
        source: MessageSource.device,
        suggestions: const ['¿Cómo está el clima aquí?', '¿Qué hora es?'],
      ),
    );
  }
}
