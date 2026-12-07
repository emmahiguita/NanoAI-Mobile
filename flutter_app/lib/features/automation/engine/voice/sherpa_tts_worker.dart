// sherpa_tts_worker.dart — Isolate persistente para síntesis FFI offline sin bloquear UI.
// QUÉ HACE: mantiene `OfflineTts` (VITS, Piper-VITS o Supertonic) cargado una sola vez en
// un isolate dedicado y genera PCM16 24kHz por oración bajo demanda.
// CÓMO FUNCIONA: recibe [SherpaTtsModelSpec], construye la config por familia de modelo e
// inicializa `sherpa.initBindings()` dentro del isolate; responde vía TransferableTypedData.
// POR QUÉ: evita jank del hilo UI y recargas de modelo por frase (< 199 líneas).
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../../../../core/services/voice/sherpa_tts_model_spec.dart';

/// Worker persistente en isolate secundario para `sherpa_onnx.OfflineTts`.
class SherpaTtsWorker {
  SherpaTtsWorker._(this._sendPort, this._isolate, this.spec);

  final SendPort _sendPort;
  final Isolate _isolate;
  final SherpaTtsModelSpec spec;
  bool _closed = false;

  /// Crea e inicializa el isolate con el modelo descrito por [spec].
  static Future<SherpaTtsWorker?> spawn({required SherpaTtsModelSpec spec}) async {
    final initPort = ReceivePort();
    try {
      final isolate = await Isolate.spawn(
        _workerMain,
        (initPort.sendPort, spec),
        debugName: 'sherpa_tts_worker',
      );
      // Supertonic carga 4 ONNX grandes; dar margen amplio al primer init.
      final port = await initPort.first.timeout(const Duration(seconds: 20));
      if (port is SendPort) {
        return SherpaTtsWorker._(port, isolate, spec);
      }
      isolate.kill(priority: Isolate.immediate);
      return null;
    } catch (_) {
      return null;
    } finally {
      initPort.close();
    }
  }

  /// Sintetiza [text] en el isolate worker y retorna bytes PCM16 24kHz mono.
  Future<Uint8List> synthesize(String text, {double speed = 1.0}) async {
    if (_closed) return Uint8List(0);
    final reply = ReceivePort();
    try {
      _sendPort.send((reply.sendPort, text, speed));
      // Supertonic es más lento que VITS; timeout por oración acorde.
      final msg = await reply.first.timeout(const Duration(seconds: 40));
      if (msg is TransferableTypedData) {
        return msg.materialize().asUint8List();
      }
      return Uint8List(0);
    } catch (_) {
      return Uint8List(0);
    } finally {
      reply.close();
    }
  }

  /// Libera `OfflineTts` y termina el isolate de forma determinista.
  void dispose() {
    if (_closed) return;
    _closed = true;
    _sendPort.send(null);
    _isolate.kill(priority: Isolate.beforeNextEvent);
  }
}

void _workerMain((SendPort, SherpaTtsModelSpec) args) {
  final (parentPort, spec) = args;
  sherpa.OfflineTts? tts;
  final inbox = ReceivePort();
  try {
    sherpa.initBindings();
    tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(model: _buildModelConfig(spec)));
    parentPort.send(inbox.sendPort);
  } catch (_) {
    parentPort.send(null);
    inbox.close();
    return;
  }

  inbox.listen((msg) {
    if (msg == null) {
      tts?.free();
      tts = null;
      inbox.close();
      return;
    }
    if (msg is (SendPort, String, double)) {
      final (replyPort, text, speed) = msg;
      try {
        final generated = tts?.generateWithConfig(
          text: text,
          config: _generationConfig(spec, speed),
        );
        if (generated == null ||
            generated.samples.isEmpty ||
            generated.sampleRate <= 0) {
          replyPort.send(null);
          return;
        }
        final pcm = _resampleFloat32ToPcm24k(
          generated.samples,
          generated.sampleRate,
        );
        replyPort.send(TransferableTypedData.fromList([pcm]));
      } catch (_) {
        replyPort.send(null);
      }
    }
  });
}

sherpa.OfflineTtsModelConfig _buildModelConfig(SherpaTtsModelSpec spec) {
  if (spec.kind == SherpaTtsModelKind.supertonic) {
    return sherpa.OfflineTtsModelConfig(
      supertonic: sherpa.OfflineTtsSupertonicModelConfig(
        durationPredictor: spec.durationPredictor,
        textEncoder: spec.textEncoder,
        vectorEstimator: spec.vectorEstimator,
        vocoder: spec.vocoder,
        ttsJson: spec.ttsJson,
        unicodeIndexer: spec.unicodeIndexer,
        voiceStyle: spec.voiceStyle,
      ),
      numThreads: 2,
    );
  }
  // VITS y Piper comparten la familia VITS (Piper fonemiza con espeak-ng-data).
  return sherpa.OfflineTtsModelConfig(
    vits: sherpa.OfflineTtsVitsModelConfig(
      model: spec.modelPath,
      tokens: spec.tokensPath,
      lexicon: spec.lexiconPath,
      dataDir: spec.dataDir,
    ),
    numThreads: 2,
  );
}

sherpa.OfflineTtsGenerationConfig _generationConfig(
  SherpaTtsModelSpec spec,
  double speed,
) {
  if (spec.kind == SherpaTtsModelKind.supertonic) {
    return sherpa.OfflineTtsGenerationConfig(
      sid: spec.sid,
      speed: speed,
      extra: {'lang': spec.lang, 'num_steps': 8},
    );
  }
  return sherpa.OfflineTtsGenerationConfig(sid: spec.sid, speed: speed);
}

Uint8List _resampleFloat32ToPcm24k(Float32List samples, int srcRate) {
  const dstRate = 24000;
  if (samples.isEmpty || srcRate <= 0) return Uint8List(0);
  final dstLen = srcRate == dstRate
      ? samples.length
      : ((samples.length * dstRate) / srcRate).round();
  if (dstLen <= 0) return Uint8List(0);

  final out = Uint8List(dstLen * 2);
  final ratio = srcRate / dstRate;
  for (var i = 0; i < dstLen; i++) {
    final pos = i * ratio;
    final idx = pos.floor();
    final frac = pos - idx;
    final s0 = samples[idx.clamp(0, samples.length - 1)];
    final s1 = samples[(idx + 1).clamp(0, samples.length - 1)];
    final interp = (s0 + (s1 - s0) * frac).clamp(-1.0, 1.0);
    final pcm16 = (interp * 32767.0).round().clamp(-32768, 32767);
    out[i * 2] = pcm16 & 0xFF;
    out[i * 2 + 1] = (pcm16 >> 8) & 0xFF;
  }
  return out;
}
