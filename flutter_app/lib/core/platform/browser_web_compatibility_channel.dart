// browser_web_compatibility_channel.dart
//
// QUÉ HACE:
// Encapsula el transporte MethodChannel seguro hacia Android (`com.nanoai/browser_compatibility`)
// e iOS (`com.nanoai/device_permissions`) con manejo defensivo de excepciones de plataforma.
//
// CÓMO FUNCIONA:
// - Convierte respuestas nativas tipadas a `bool` o `Map<String, dynamic>` sin propagar fallos
//   cuando el canal no está registrado en plataformas de escritorio (Windows/macOS/Linux).
//
// POR QUÉ EXISTE:
// Separa el transporte de bajo nivel de la fachada pública `BrowserWebCompatibilityBridge`,
// manteniendo cada archivo modular y por debajo de 200 líneas.

part of 'browser_web_compatibility_bridge.dart';

extension _BrowserWebCompatibilityTransport on BrowserWebCompatibilityBridge {
  Future<bool> _invokeBool(String method, [Map<String, Object?>? args]) async {
    try {
      return await BrowserWebCompatibilityBridge._channel.invokeMethod<bool>(
            method,
            args,
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<Map<String, dynamic>> _invokeMap(
    String method,
    Map<String, Object?> args,
  ) async {
    try {
      final raw = await BrowserWebCompatibilityBridge._channel
          .invokeMapMethod<Object?, Object?>(method, args);
      return raw == null
          ? const {}
          : raw.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException {
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }

  /// Solicita autorización nativa de cámara o micrófono en iOS tras validar el origen web.
  Future<bool> _requestIosPermission(String permission) async =>
      await BrowserWebCompatibilityBridge._iosPermissions.invokeMethod<bool>(
        'requestPermission',
        {'permission': permission},
      ) ??
      false;
}
