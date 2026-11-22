import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Puente con Android para capacidades WebView++ que flutter_inappwebview no expone en Dart.
///
/// QUÉ HACE:
/// - Sincroniza User-Agent + Client Hints y permisos WebRTC (capacidades existentes).
/// - Expone perfiles aislados MULTI_PROFILE, política nativa de cookies de terceros
///   y monitoreo de bloqueos del proceso renderer (WebViewRenderProcessClient).
///
/// CÓMO SE CONECTA:
/// - Canal `com.nanoai/browser_compatibility` atendido por `BrowserCompatibilityChannelHandler.kt`.
class BrowserWebCompatibilityBridge {
  const BrowserWebCompatibilityBridge();

  static const _channel = MethodChannel('com.nanoai/browser_compatibility');
  static const _iosPermissions = MethodChannel('com.nanoai/device_permissions');
  static bool _handlerRegistered = false;
  static void Function(Map<String, dynamic> event)? _onRendererEvent;

  /// Registra el receptor de eventos nativos del proceso renderer (unresponsive / responsive).
  static void setRendererEventListener(
    void Function(Map<String, dynamic> event)? listener,
  ) {
    _onRendererEvent = listener;
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onRendererEvent' && call.arguments is Map) {
        final map = Map<String, dynamic>.from(call.arguments as Map);
        _onRendererEvent?.call(map);
      }
    });
  }

  /// Cambia juntos el User-Agent clásico y sus Client Hints antes de navegar.
  Future<bool> setDesktopIdentity(
    InAppWebViewController controller, {
    required bool enabled,
    bool forceMobileLayout = false,
  }) async {
    return _invokeBool('setDesktopIdentity', {
      'viewId': controller.getViewId()?.toString() ?? '',
      'enabled': enabled,
      'forceMobileLayout': forceMobileLayout,
    });
  }

  /// Solicita al sistema solo cámara/micrófono pedidos por la página aprobada.
  Future<bool> requestMediaPermissions({
    required bool camera,
    required bool microphone,
  }) async {
    if (!camera && !microphone) return true;
    try {
      if (Platform.isIOS) {
        if (camera && !await _requestIosPermission('camera')) return false;
        return !microphone || await _requestIosPermission('microphone');
      }
      return await _invokeBool('requestMediaPermissions', {
        'camera': camera,
        'microphone': microphone,
      });
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Verifica si el WebView instalado en Android soporta MULTI_PROFILE.
  Future<bool> isMultiProfileSupported() async {
    if (!Platform.isAndroid) return false;
    return _invokeBool('isMultiProfileSupported');
  }

  /// Crea o abre un perfil aislado en ProfileStore (default, private-<id>, agent-<id>).
  Future<Map<String, dynamic>> createProfile(String profileName) async {
    if (!Platform.isAndroid) return const {'supported': false, 'created': false};
    return _invokeMap('createProfile', {'profileName': profileName});
  }

  /// Destruye un perfil aislado y borra sus cookies, caché y storage.
  Future<Map<String, dynamic>> destroyProfile(String profileName) async {
    if (!Platform.isAndroid) return const {'supported': false, 'destroyed': false};
    return _invokeMap('destroyProfile', {'profileName': profileName});
  }

  /// Asigna el perfil nativo a un WebView recién creado antes de su primera navegación.
  Future<Map<String, dynamic>> setActiveProfile(
    InAppWebViewController controller,
    String profileName,
  ) async {
    if (!Platform.isAndroid) return const {'supported': false, 'applied': false};
    final viewId = controller.getViewId()?.toString() ?? '';
    if (viewId.isEmpty) return const {'supported': false, 'applied': false};
    return _invokeMap('setActiveProfile', {
      'viewId': viewId,
      'profileName': profileName,
    });
  }

  /// Devuelve los nombres de perfiles existentes en ProfileStore.
  Future<List<String>> listProfiles() async {
    if (!Platform.isAndroid) return const ['Default'];
    try {
      final result = await _channel.invokeListMethod<String>('listProfiles');
      return result ?? const ['Default'];
    } on PlatformException {
      return const ['Default'];
    } on MissingPluginException {
      return const ['Default'];
    }
  }

  /// Aplica CookieManager.setAcceptThirdPartyCookies directamente al WebView nativo.
  Future<bool> setThirdPartyCookies(
    InAppWebViewController controller, {
    required bool allow,
  }) async {
    if (!Platform.isAndroid) return false;
    final viewId = controller.getViewId()?.toString() ?? '';
    if (viewId.isEmpty) return false;
    return _invokeBool('setThirdPartyCookies', {
      'viewId': viewId,
      'allow': allow,
    });
  }

  /// Limpia las cookies solo del perfil indicado sin tocar las del perfil Default.
  Future<bool> clearProfileCookies(String profileName) async {
    if (!Platform.isAndroid) return false;
    return _invokeBool('clearProfileCookies', {'profileName': profileName});
  }

  /// Adjunta WebViewRenderProcessClient nativo para detectar pestañas colgadas.
  Future<bool> attachRendererMonitor(
    InAppWebViewController controller, {
    required String tabId,
  }) async {
    if (!Platform.isAndroid) return false;
    final viewId = controller.getViewId()?.toString() ?? '';
    if (viewId.isEmpty || tabId.isEmpty) return false;
    return _invokeBool('attachRendererMonitor', {
      'viewId': viewId,
      'tabId': tabId,
    });
  }

  /// Solicita terminar el proceso renderer congelado de una pestaña concreta.
  Future<bool> terminateRenderer(String tabId) async {
    if (!Platform.isAndroid || tabId.isEmpty) return false;
    return _invokeBool('terminateRenderer', {'tabId': tabId});
  }

  /// Libera las referencias nativas del monitor al cerrar una pestaña.
  Future<void> detachRendererMonitor(String tabId) async {
    if (!Platform.isAndroid || tabId.isEmpty) return;
    await _invokeBool('detachRendererMonitor', {'tabId': tabId});
  }

  /// Inspecciona localmente un archivo descargado (SHA-256, MIME real y manifiesto APK).
  Future<Map<String, dynamic>> inspectDownloadedFile({
    required String path,
    required String declaredMime,
    required String sourceUrl,
  }) async {
    if (!Platform.isAndroid || path.isEmpty) return const {'ok': false};
    return _invokeMap('inspectDownloadedFile', {
      'path': path,
      'declaredMime': declaredMime,
      'sourceUrl': sourceUrl,
    });
  }

  Future<bool> _invokeBool(String method, [Map<String, Object?>? args]) async {
    try { return await _channel.invokeMethod<bool>(method, args) ?? false; }
    on PlatformException { return false; }
    on MissingPluginException { return false; }
  }

  Future<Map<String, dynamic>> _invokeMap(String method, Map<String, Object?> args) async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(method, args);
      return raw == null ? const {} : raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException { return const {}; }
    on MissingPluginException { return const {}; }
  }

  /// Usa la autorización de iOS tras la aprobación del origen web.
  Future<bool> _requestIosPermission(String permission) async =>
      await _iosPermissions.invokeMethod<bool>('requestPermission', {
        'permission': permission,
      }) ??
      false;
}
