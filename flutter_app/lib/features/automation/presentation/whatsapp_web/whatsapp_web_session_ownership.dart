// whatsapp_web_session_ownership.dart
//
// QUÉ HACE:
// Gestiona la titularidad única de la sesión WhatsApp Web entre el Centro de Mensajería
// y la pantalla visible, evitando colisiones de controladores y fugas de WebView.
//
// CÓMO FUNCIONA:
// - En Android e iOS conserva una instancia viva mediante `InAppWebViewKeepAlive`.
// - En Windows desactiva `keepAlive` en memoria porque `flutter_inappwebview_windows`
//   fuga `HWND` y lanza `TypeError` al rehidratar canales, mientras WebView2 ya persiste
//   cookies, IndexedDB y sesión vinculada en disco (`EBWebView/Default`).
//
// POR QUÉ EXISTE:
// Garantiza reaperturas ilimitadas de WhatsApp Web sin cierres ni procesos huérfanos.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

abstract final class WhatsAppWebSessionOwnership {
  static InAppWebViewKeepAlive keepAlive = InAppWebViewKeepAlive();
  static final foreground = ValueNotifier<bool>(false);
  static bool created = false;
  static int _foregroundOwners = 0;
  static int generation = 0;

  /// En Windows el perfil persistente de WebView2 conserva la sesión sin KeepAlive en RAM.
  static bool get supportsKeepAlive => !Platform.isWindows;

  /// Devuelve el token KeepAlive solo en plataformas cuyo plugin soporta rehidratación segura.
  static InAppWebViewKeepAlive? get effectiveKeepAlive =>
      supportsKeepAlive ? keepAlive : null;

  /// Indica si existe una instancia retenida en memoria lista para reutilizarse sin URL inicial.
  static bool get effectiveCreated => supportsKeepAlive && created;

  /// Registra un dueño visible (ruta, split o visor de historial) y oculta el host en segundo plano.
  static void acquireForeground() {
    _foregroundOwners++;
    if (!foreground.value) foreground.value = true;
  }

  /// Libera un dueño visible; solo reactiva el host en segundo plano cuando no queda ninguno activo.
  static void releaseForeground() {
    if (_foregroundOwners > 0) _foregroundOwners--;
    if (_foregroundOwners == 0 && foreground.value) {
      foreground.value = false;
    }
  }

  /// Rota el KeepAlive y la generación de Key si el renderer de Chromium/WebKit murió por memoria.
  static void resetAfterRendererCrash() {
    keepAlive = InAppWebViewKeepAlive();
    created = false;
    generation++;
  }
}
