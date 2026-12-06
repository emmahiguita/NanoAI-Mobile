import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'siata_live_models.dart';

/// Historial acotado y **persistente** de barridos reales del geoportal de SIATA.
///
/// QUÉ HACE: Descarga la reflectividad actual, añade solo cuando cambian los bytes y
///           conserva los últimos barridos en disco para que el radar **anime** nítido
///           incluso tras reiniciar la app (antes vivía solo en memoria y se reseteaba).
/// CÓMO FUNCIONA: Dedupe por hash SHA-256, retención por tiempo y presupuesto de bytes;
///           carga/guarda un JSON pequeño en el directorio de soporte de la app.
/// POR QUÉ EXISTE: SIATA solo publica el barrido actual (sin API de histórico), así que
///           el movimiento real se construye acumulando sus propios barridos.
abstract final class SiataReflectivityFeed {
  static const _endpoint =
      'https://geoportal.siata.gov.co/fastgeoapi/geodata/radar/3/reflectividad';
  // Límites WGS84 de la capa de reflectividad en el geoportal oficial.
  static const _bounds = [-76.6, 5.1, -74.3, 7.3];
  static const _maxImageBytes = 192 * 1024;
  static const _maxHistoryBytes = 640 * 1024;
  static const _maxFrames = 6;
  static const _retention = Duration(minutes: 120);
  static final _frames =
      <({String image, String hash, DateTime seen, int size})>[];
  static Future<SiataRadarStatus?>? _active;
  static DateTime? _lastPoll;
  static bool _loaded = false;
  static String? _path;

  /// Ruta del cache JSON (una sola resolución por proceso).
  static Future<String> _filePath() async {
    _path ??= '${(await getApplicationSupportDirectory()).path}/siata_radar_frames.json';
    return _path!;
  }

  /// Carga barridos persistidos (dentro de la retención) una sola vez por proceso.
  static Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = File(await _filePath());
      if (!await file.exists()) return;
      final now = DateTime.now().toUtc();
      for (final item in (jsonDecode(await file.readAsString()) as List)) {
        final seen = DateTime.tryParse('${item['seen']}');
        if (seen == null || now.difference(seen) > _retention) continue;
        final size = (item['size'] as num?)?.toInt() ?? 0;
        _frames.add((
          image: '${item['image']}',
          hash: '${item['hash']}',
          seen: seen,
          size: size,
        ));
      }
    } catch (_) {/* cache corrupta: se ignora y se reescribe en el próximo barrido */}
  }

  /// Guarda los barridos actuales para que el historial sobreviva al reinicio.
  static Future<void> _persist() async {
    try {
      final data = [
        for (final f in _frames)
          {'image': f.image, 'hash': f.hash, 'seen': f.seen.toIso8601String(), 'size': f.size},
      ];
      await File(await _filePath()).writeAsString(jsonEncode(data));
    } catch (_) {}
  }

  /// Obtiene la imagen en Dart porque la fuente pública carece de cabeceras CORS.
  static Future<SiataRadarStatus?> fetch(http.Client client) async {
    await _ensureLoaded();
    final active = _active;
    if (active != null) return active;
    final lastPoll = _lastPoll;
    if (lastPoll != null &&
        DateTime.now().difference(lastPoll) < const Duration(seconds: 25)) {
      return _status();
    }
    final load = _poll(client);
    _active = load;
    try {
      return await load;
    } finally {
      _lastPoll = DateTime.now();
      _active = null;
    }
  }

  /// Solo agrega una imagen cuando cambian los bytes publicados por SIATA.
  static Future<SiataRadarStatus?> _poll(http.Client client) async {
    var added = false;
    try {
      final response = await client
          .get(Uri.parse(_endpoint), headers: {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 5));
      final bytes = response.bodyBytes;
      final valid =
          response.statusCode == 200 &&
          response.headers['content-type']?.startsWith('image/webp') == true &&
          bytes.length >= 16 &&
          bytes.length <= _maxImageBytes &&
          ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP';
      if (valid) {
        final hash = sha256.convert(bytes).toString();
        if (_frames.lastOrNull?.hash != hash) {
          _frames.add((
            image: 'data:image/webp;base64,${base64Encode(bytes)}',
            hash: hash,
            seen: DateTime.now().toUtc(),
            size: bytes.length,
          ));
          added = true;
          while (_frames.length > _maxFrames ||
              _frames.fold(0, (sum, f) => sum + f.size) > _maxHistoryBytes) {
            _frames.removeAt(0);
          }
        }
      }
    } on Exception {
      // El último barrido recibido sigue disponible hasta el límite de retención.
    }
    if (added) await _persist();
    return _status();
  }

  /// La API no publica la hora de captura. Se etiqueta la primera recepción.
  static SiataRadarStatus? _status() {
    final now = DateTime.now().toUtc();
    final last = _frames.lastOrNull;
    if (last == null || now.difference(last.seen) > _retention) return null;
    return SiataRadarStatus(
      isFresh: true,
      lastFrameTime: last.seen.toIso8601String(),
      ageMinutes: now.difference(last.seen).inMinutes,
      bounds: _bounds,
      timesAreReceipts: true,
      frames: [
        for (final frame in _frames)
          if (now.difference(frame.seen) <= _retention)
            {'time': frame.seen.toIso8601String(), 'image': frame.image},
      ],
    );
  }
}
