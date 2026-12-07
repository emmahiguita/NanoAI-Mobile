// QUÉ HACE: Clasifica una cámara pública antes de mostrarla en Nano, para no
// importar enlaces que parecen en directo pero están caídos o son fotos viejas.
// CÓMO FUNCIONA: Pide la URL con presupuesto corto, mira tipo de contenido y,
// si se pide, compara dos descargas separadas para detectar si la imagen cambia.
// POR QUÉ: Los directorios publican cifras sin auditar; la app debe decidir con
// evidencia (respuesta real) y degradar a "sin señal" en vez de mentir.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'camera_feed_probe.dart';

/// Estado verificable de una fuente de cámara.
enum CameraFeedStatus {
  /// Flujo continuo (HLS/MP4) con segmentos disponibles.
  liveVideo,

  /// Imagen real que responde y se actualiza (o es muy reciente).
  liveImage,

  /// Imagen real pero con marca de tiempo antigua o sin cambios.
  delayed,

  /// Sin respuesta útil: 4xx/5xx, timeout o cuerpo vacío.
  offline,

  /// No se pudo determinar el tipo con la evidencia obtenida.
  unknown,
}

/// Resultado de una comprobación, con la evidencia que la sustenta.
class CameraFeedResult {
  const CameraFeedResult({
    required this.status,
    this.contentType,
    this.bytes = 0,
    this.lastModified,
    this.latency,
    this.detail = '',
  });

  final CameraFeedStatus status;
  final String? contentType;
  final int bytes;
  final DateTime? lastModified;
  final Duration? latency;
  final String detail;

  /// Etiqueta en español para la ficha de la cámara.
  String get label => switch (status) {
        CameraFeedStatus.liveVideo => 'Vídeo en directo',
        CameraFeedStatus.liveImage => 'Imagen en vivo',
        CameraFeedStatus.delayed => 'Imagen con retraso',
        CameraFeedStatus.offline => 'Sin señal',
        CameraFeedStatus.unknown => 'Sin verificar',
      };

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'label': label,
        'contentType': contentType,
        'bytes': bytes,
        'lastModified': lastModified?.toIso8601String(),
        'latencyMs': latency?.inMilliseconds,
        'detail': detail,
      };
}

/// Comprueba disponibilidad y tipo de una cámara sin bloquear la interfaz.
abstract final class CameraFeedVerifier {
  /// Descarga la URL y devuelve su clasificación.
  ///
  /// [detectRefresh] hace una segunda lectura para probar si la imagen cambia;
  /// [budget] limita cada petición para no retener la interfaz.
  static Future<CameraFeedResult> check(
    http.Client client,
    String url, {
    bool detectRefresh = false,
    Duration budget = const Duration(seconds: 5),
  }) async {
    final watch = Stopwatch()..start();
    try {
      final first = await CameraFeedProbe.fetch(client, url, budget);
      if (first == null) {
        return const CameraFeedResult(status: CameraFeedStatus.offline, detail: 'Sin respuesta');
      }
      final type = (first.headers['content-type'] ?? '').toLowerCase();
      final body = first.bodyBytes;
      if (body.isEmpty) {
        return CameraFeedResult(
          status: CameraFeedStatus.offline,
          contentType: type,
          detail: 'Respuesta vacía',
          latency: watch.elapsed,
        );
      }
      final lastModified = DateTime.tryParse(first.headers['last-modified'] ?? '')?.toLocal();

      if (CameraFeedProbe.isPlaylist(type, body)) {
        final text = utf8.decode(body.take(4096).toList(), allowMalformed: true);
        final isLive = text.contains('#EXTM3U') && !text.contains('#EXT-X-ENDLIST');
        return CameraFeedResult(
          status: isLive ? CameraFeedStatus.liveVideo : CameraFeedStatus.unknown,
          contentType: type,
          bytes: body.length,
          lastModified: lastModified,
          latency: watch.elapsed,
          detail: isLive ? 'Lista HLS con segmentos' : 'Lista HLS cerrada o incompleta',
        );
      }
      if (CameraFeedProbe.isVideo(type, body)) {
        return CameraFeedResult(
          status: CameraFeedStatus.liveVideo,
          contentType: type,
          bytes: body.length,
          lastModified: lastModified,
          latency: watch.elapsed,
          detail: 'Flujo de vídeo',
        );
      }
      if (!CameraFeedProbe.isImage(type, body)) {
        return CameraFeedResult(
          status: CameraFeedStatus.unknown,
          contentType: type,
          bytes: body.length,
          latency: watch.elapsed,
          detail: 'Tipo de contenido no reconocido',
        );
      }

      final age = lastModified == null ? null : DateTime.now().difference(lastModified);
      if (!detectRefresh) {
        final fresh = age != null && age.inMinutes <= 15;
        return CameraFeedResult(
          status: fresh || age == null ? CameraFeedStatus.liveImage : CameraFeedStatus.delayed,
          contentType: type,
          bytes: body.length,
          lastModified: lastModified,
          latency: watch.elapsed,
          detail: age == null ? 'Imagen válida' : 'Última marca: hace ${age.inMinutes} min',
        );
      }

      // Segunda lectura: demuestra si la foto realmente se refresca.
      await Future<void>.delayed(const Duration(milliseconds: 900));
      final second = await CameraFeedProbe.fetch(client, url, budget);
      final changed = second == null || !CameraFeedProbe.sameBytes(body, second.bodyBytes);
      return CameraFeedResult(
        status: changed ? CameraFeedStatus.liveImage : CameraFeedStatus.delayed,
        contentType: type,
        bytes: body.length,
        lastModified: lastModified,
        latency: watch.elapsed,
        detail: changed ? 'La imagen cambió entre lecturas' : 'La imagen no cambió entre lecturas',
      );
    } on Object catch (error) {
      return CameraFeedResult(
        status: CameraFeedStatus.offline,
        latency: watch.elapsed,
        detail: '${error.runtimeType}',
      );
    } finally {
      watch.stop();
    }
  }

  /// Verifica varias cámaras en paralelo con un máximo de conexiones abiertas.
  static Future<Map<String, CameraFeedResult>> checkAll(
    List<String> urls, {
    int concurrency = 6,
    bool detectRefresh = false,
    Duration budget = const Duration(seconds: 5),
    http.Client? client,
  }) async {
    final own = client ?? http.Client();
    final results = <String, CameraFeedResult>{};
    try {
      for (var i = 0; i < urls.length; i += concurrency) {
        final chunk = urls.skip(i).take(concurrency);
        final entries = await Future.wait([
          for (final url in chunk)
            check(own, url, detectRefresh: detectRefresh, budget: budget)
                .then((result) => MapEntry(url, result)),
        ]);
        for (final entry in entries) {
          results[entry.key] = entry.value;
        }
      }
    } finally {
      if (client == null) own.close();
    }
    return results;
  }
}
