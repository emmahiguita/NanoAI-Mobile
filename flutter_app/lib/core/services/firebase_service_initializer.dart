// QUÉ: Inicializa Firebase Core y Crashlytics de forma segura y resiliente.
// CÓMO: Configura el capturador de errores fatales en PlatformDispatcher y FlutterError.
// POR QUÉ: Permite telemetría en producción sin comprometer la ejecución local offline (< 60 líneas).

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Inicializador de telemetría y diagnóstico en la nube con Firebase.
class FirebaseServiceInitializer {
  const FirebaseServiceInitializer._();

  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  /// Inicializa Firebase y conecta el reporte de errores de Crashlytics.
  /// En escritorio o entornos sin configuración nativa móvil omite Crashlytics limpiamente.
  static Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      await Firebase.initializeApp();

      // En desarrollo o debug podemos mantener la recolección desactivada o activa
      if (kDebugMode) {
        await FirebaseCrashlytics.instance
            .setCrashlyticsCollectionEnabled(false);
      } else {
        await FirebaseCrashlytics.instance
            .setCrashlyticsCollectionEnabled(true);
      }

      // Captura excepciones no controladas de la interfaz Flutter
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

      // Captura errores asíncronos no controlados del motor nativo Dart
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      _initialized = true;
      debugPrint('[FirebaseService] Firebase y Crashlytics inicializados exitosamente.');
    } catch (e) {
      debugPrint('[FirebaseService] Inicio seguro sin Firebase (modo local/offline): $e');
    }
  }
}
