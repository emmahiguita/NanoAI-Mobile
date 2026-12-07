// nano_tts_voice_resolver.dart — Selección automática de voz TTS local por RAM y disco.
//
// QUÉ HACE: elige la mejor voz offline disponible en orden de naturalidad:
// 1) Supertonic 3 (129 MB, 10 voces es) si la RAM lo permite; 2) Piper es_MX (67 MB);
// 3) VITS CSS10 (voz actual); y devuelve `null` si ninguna está lista.
// CÓMO FUNCIONA: cada store valida archivos en disco sin re-descargar; [triggerBestDownload]
// dispara la descarga del mejor candidato acorde a la RAM (single-flight por store).
// POR QUÉ: el usuario no elige archivos: la app usa lo que ya está descargado y mejora
// sola al descargar voces nuevas (< 80 líneas).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../performance/nano_device_performance_tier.dart';
import 'piper_tts_model_store.dart';
import 'sherpa_tts_model_spec.dart';
import 'sherpa_tts_model_store.dart';
import 'supertonic_tts_model_store.dart';

abstract final class NanoTtsVoiceResolver {
  /// ¿La RAM permite Supertonic? (mid/high: >4.5 GB; hiberna a los 60s si no se usa).
  static bool _supertonicAllowed(NanoDevicePerformanceTier tier) =>
      !tier.isLowRam && !tier.isExtremeLowRam;

  /// Devuelve el spec de la mejor voz local lista, o `null` si no hay ninguna.
  /// Filosofía NanoRuntime: gama ultra baja (<1.8 GB) no carga TTS local (el TTS de
  /// sistema responde con memoria mínima); Supertonic solo con RAM media/alta.
  static Future<SherpaTtsModelSpec?> resolveBest() async {
    final tier = NanoDevicePerformanceTier.instance;
    await tier.init();
    if (tier.isExtremeLowRam) return null;
    if (_supertonicAllowed(tier)) {
      final supertonic = await SupertonicTtsModelStore.instance.spec();
      if (supertonic != null) return _log(supertonic);
    }
    final piper = await PiperTtsModelStore.instance.spec();
    if (piper != null) return _log(piper);
    final vitsStore = SherpaTtsModelStore.instance;
    if (await vitsStore.checkReady()) {
      final model = vitsStore.modelPath;
      final tokens = vitsStore.tokensPath;
      if (model != null && tokens != null) {
        return _log(
          SherpaTtsModelSpec(
            kind: SherpaTtsModelKind.vits,
            modelPath: model,
            tokensPath: tokens,
            sid: 0,
            lang: 'es',
          ),
        );
      }
    }
    debugPrint('[tts_voice] sin voz local lista (usa TTS de sistema)');
    return null;
  }

  static SherpaTtsModelSpec _log(SherpaTtsModelSpec spec) {
    debugPrint('[tts_voice] seleccionada: ${spec.kind.name}');
    return spec;
  }

  /// ¿Existe al menos una voz local lista en disco?
  static Future<bool> hasAnyLocalVoice() async => await resolveBest() != null;

  /// Dispara la descarga de fondo del mejor candidato según la RAM del dispositivo.
  /// NanoRuntime: media/alta baja Supertonic; baja baja Piper; ultra baja no baja nada.
  static Future<void> triggerBestDownload() async {
    final tier = NanoDevicePerformanceTier.instance;
    await tier.init();
    if (tier.isExtremeLowRam) return;
    if (_supertonicAllowed(tier)) {
      unawaited(SupertonicTtsModelStore.instance.ensureDownloaded());
    } else {
      unawaited(PiperTtsModelStore.instance.ensureDownloaded());
    }
  }

  /// Dispara la descarga de una voz MEJOR que la actual cuando el tier lo permite
  /// (sin esto, quien ya tiene VITS nunca recibía Supertonic/Piper).
  static Future<void> triggerUpgradeIfAvailable(SherpaTtsModelSpec current) async {
    final tier = NanoDevicePerformanceTier.instance;
    await tier.init();
    if (tier.isExtremeLowRam) return;
    if (_supertonicAllowed(tier) && current.kind != SherpaTtsModelKind.supertonic) {
      unawaited(SupertonicTtsModelStore.instance.ensureDownloaded());
    } else if (!_supertonicAllowed(tier) &&
        current.kind == SherpaTtsModelKind.vits) {
      unawaited(PiperTtsModelStore.instance.ensureDownloaded());
    }
  }
}
