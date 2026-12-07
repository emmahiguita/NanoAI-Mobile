// nano_sherpa_whisper_worker.dart — Isolate persistente y único dueño del OfflineRecognizer.
// QUÉ HACE: Mantiene `sherpa.OfflineRecognizer` cargado una sola vez en un isolate dedicado
//           y decodifica segmentos PCM16→Float32 de uno en uno, serializados.
// CÓMO FUNCIONA: `initBindings()` + `createAsync(config)` corren DENTRO del isolate; el
//                puntero nativo jamás sale de él. Cada `transcribe` espera su respuesta por
//                ReceivePort; la muerte del isolate se detecta con `onExit`.
// POR QUÉ EXISTE: Elimina la race condition de nano_sherpa_whisper_stt (decode concurrente
//                 sobre el mismo OfflineRecognizer C++ y use-after-free tras timeout) (< 199 líneas).
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Worker persistente que posee el [sherpa.OfflineRecognizer] en un isolate secundario.
class NanoSherpaWhisperWorker {
  NanoSherpaWhisperWorker._(this._sendPort, this._isolate) {
    _exitPort = ReceivePort();
    _isolate.addOnExitListener(_exitPort.sendPort);
    _exitSub = _exitPort.listen((_) => _onExit());
  }

  final SendPort _sendPort;
  final Isolate _isolate;
  late final ReceivePort _exitPort;
  late final StreamSubscription<dynamic> _exitSub;
  final Set<Completer<String?>> _pending = <Completer<String?>>{};
  bool _closed = false;
  bool _dead = false;

  /// Verdadero mientras el isolate siga vivo y aceptando peticiones.
  bool get isAlive => !_closed && !_dead;

  /// Crea el isolate e inicializa bindings y recognizer dentro de él.
  /// Devuelve null si el arranque falla o excede 30s.
  static Future<NanoSherpaWhisperWorker?> spawn({
    required String encoder,
    required String decoder,
    required String tokens,
    required String langCode,
    required int threads,
  }) async {
    final initPort = ReceivePort();
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn(
        _workerMain,
        (initPort.sendPort, encoder, decoder, tokens, langCode, threads),
        debugName: 'nano_sherpa_whisper_worker',
      );
      final port = await initPort.first.timeout(const Duration(seconds: 30));
      if (port is SendPort) return NanoSherpaWhisperWorker._(port, isolate);
      isolate.kill(priority: Isolate.immediate);
      return null;
    } catch (_) {
      isolate?.kill(priority: Isolate.immediate);
      return null;
    } finally {
      initPort.close();
    }
  }

  /// Decodifica [samples] (Float32 16kHz mono) y responde el texto, o null si muere.
  Future<String?> transcribe(Float32List samples, {required int sampleRate}) async {
    if (_closed || _dead || samples.isEmpty) return null;
    final reply = ReceivePort();
    final completer = Completer<String?>();
    _pending.add(completer);
    reply.listen((msg) {
      if (!completer.isCompleted) {
        completer.complete(msg is String ? msg : null);
      }
      reply.close();
    });
    try {
      final bytes = samples.buffer
          .asUint8List(samples.offsetInBytes, samples.lengthInBytes);
      _sendPort.send((
        reply.sendPort,
        TransferableTypedData.fromList([bytes]),
        sampleRate,
      ));
      return await completer.future;
    } catch (_) {
      reply.close();
      return null;
    } finally {
      _pending.remove(completer);
    }
  }

  /// Envía el comando kill; el isolate libera el recognizer antes de terminar.
  void dispose() {
    if (_closed) return;
    _closed = true;
    try {
      _sendPort.send(null);
    } catch (_) {}
  }

  void _onExit() {
    _dead = true;
    final pending = _pending.toList();
    _pending.clear();
    for (final c in pending) {
      if (!c.isCompleted) c.complete(null);
    }
    _exitSub.cancel();
    _exitPort.close();
  }
}

/// Punto de entrada del isolate: crea el recognizer y atiende peticiones.
Future<void> _workerMain((SendPort, String, String, String, String, int) args) async {
  final (parentPort, encoder, decoder, tokens, langCode, threads) = args;
  final inbox = ReceivePort();
  sherpa.OfflineRecognizer? rec;
  try {
    sherpa.initBindings();
    rec = await sherpa.OfflineRecognizer.createAsync(
      _buildConfig(encoder, decoder, tokens, langCode, threads),
    );
    parentPort.send(inbox.sendPort);
  } catch (e) {
    debugPrint('[whisper_worker] spawn error: $e');
    parentPort.send(null);
    inbox.close();
    return;
  }

  inbox.listen((msg) {
    if (msg == null) {
      // Comando dispose: liberar el recognizer y cerrar el isolate.
      try {
        rec?.free();
      } catch (_) {}
      rec = null;
      inbox.close();
      return;
    }
    if (msg is (SendPort, TransferableTypedData, int)) {
      final (replyPort, data, sampleRate) = msg;
      replyPort.send(_decode(rec, data, sampleRate));
    }
  });
}

/// Decodifica un segmento y devuelve el texto (null si falla o no hay recognizer).
String? _decode(sherpa.OfflineRecognizer? rec, TransferableTypedData data, int sampleRate) {
  if (rec == null) return null;
  final stream = rec.createStream();
  try {
    final bytes = data.materialize().asUint8List();
    final samples = Float32List.view(
      bytes.buffer,
      bytes.offsetInBytes,
      bytes.lengthInBytes ~/ 4,
    );
    stream.acceptWaveform(samples: samples, sampleRate: sampleRate);
    rec.decode(stream);
    return rec.getResult(stream).text;
  } catch (_) {
    return null;
  } finally {
    stream.free();
  }
}

/// Configuración Whisper INT8 idéntica a la usada antes del refactor.
sherpa.OfflineRecognizerConfig _buildConfig(
  String encoder, String decoder, String tokens, String langCode, int threads) {
  return sherpa.OfflineRecognizerConfig(
    model: sherpa.OfflineModelConfig(
      whisper: sherpa.OfflineWhisperModelConfig(
        encoder: encoder,
        decoder: decoder,
        language: langCode,
        task: 'transcribe',
        tailPaddings: 1000,
      ),
      tokens: tokens,
      modelType: 'whisper',
      numThreads: threads,
      debug: false,
      provider: 'cpu',
    ),
  );
}
