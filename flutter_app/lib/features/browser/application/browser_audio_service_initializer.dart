import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import 'browser_audio_handler.dart';

/// Registra controles multimedia en Android y configura la sesión de audio sin
/// disputar AudioFocus contra el `AudioFocusDelegate` interno de Chromium WebView.
///
/// QUÉ HACE:
/// - Inicializa `AudioService` con `androidStopForegroundOnPause: false` para
///   mantener vivo el ForegroundService multimedia entre cambios de pista.
/// - Configura `AudioSessionConfiguration.music()` y conecta `becomingNoisy`
///   (desconexión de audífonos/Bluetooth) para pausar limpiamente la reproducción.
///
/// POR QUÉ NO LLAMA `setActive(true)`:
/// Chromium ya solicita AudioFocus con su propio `AudioFocusDelegate` en el mismo
/// UID; pedir otro AudioFocus desde `audio_session` revocaría el de Chromium y
/// pausaría el vídeo de YouTube.
Future<void> initializeBrowserAudioService(BrowserAudioHandler handler) async {
  // En Windows/macOS/Linux no existe ForegroundService multimedia de Android ni AudioSession móvil.
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  try {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    handler.bindBecomingNoisy(session.becomingNoisyEventStream);
  } on Object catch (error) {
    debugPrint('[audio-session] Configuración no disponible: $error');
  }
  try {
    await AudioService.init(
      builder: () => handler,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'dev.nanoai.channel.audio',
        androidNotificationChannelName: 'Reproducción del navegador',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
      ),
    );
  } on Object catch (error, stackTrace) {
    debugPrint('[audio-service] No se pudo iniciar: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
