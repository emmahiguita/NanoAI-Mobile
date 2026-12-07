/// QUÉ HACE: Enlaces `@Native` FFI hacia `nano_desktop_runtime.dll` (Rust).
/// CÓMO FUNCIONA: Ejecuta llamadas bloqueantes en `Isolate.run` y libera cada puntero C/bytes.
/// POR QUÉ: Desacopla Flutter de canales móviles ausentes en Windows manteniendo fluidez UI.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

const _asset = 'package:nanoai/core/platform/desktop_rust_bindings.dart';

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)>(
  symbol: 'nano_desktop_store_dispatch',
  assetId: _asset,
)
external Pointer<Utf8> _storeDispatch(
  Pointer<Utf8> method,
  Pointer<Utf8> argsJson,
);

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)>(
  symbol: 'nano_desktop_speech_dispatch',
  assetId: _asset,
)
external Pointer<Utf8> _speechDispatch(
  Pointer<Utf8> method,
  Pointer<Utf8> argsJson,
);

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)>(
  symbol: 'nano_desktop_models_dispatch',
  assetId: _asset,
)
external Pointer<Utf8> _modelsDispatch(
  Pointer<Utf8> method,
  Pointer<Utf8> argsJson,
);

@Native<Float Function()>(symbol: 'nano_desktop_speech_rms', assetId: _asset)
external double _speechRms();

@Native<Pointer<Utf8> Function()>(
  symbol: 'nano_desktop_metrics_json',
  assetId: _asset,
)
external Pointer<Utf8> _metricsJson();

@Native<Pointer<Uint8> Function(Int32, Pointer<Size>)>(
  symbol: 'nano_desktop_capture_screen_bgra',
  assetId: _asset,
)
external Pointer<Uint8> _captureScreenBgra(int maxDim, Pointer<Size> outLen);

@Native<Void Function(Pointer<Utf8>)>(
  symbol: 'nano_desktop_free_string',
  assetId: _asset,
)
external void _freeString(Pointer<Utf8> ptr);

@Native<Void Function(Pointer<Uint8>, Size)>(
  symbol: 'nano_desktop_free_bytes',
  assetId: _asset,
)
external void _freeBytes(Pointer<Uint8> ptr, int len);

@Native<Void Function()>(symbol: 'nano_desktop_shutdown', assetId: _asset)
external void _shutdown();

Map<String, dynamic> _invokeNativeString(
  Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>) fn,
  String method,
  String argsJson,
) {
  final mPtr = method.toNativeUtf8();
  final aPtr = argsJson.toNativeUtf8();
  try {
    final out = fn(mPtr, aPtr);
    if (out == nullptr) {
      return const {'ok': false, 'code': 'NULL', 'error': 'Respuesta nula'};
    }
    try {
      final decoded = jsonDecode(out.toDartString());
      return decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded as Map);
    } finally {
      _freeString(out);
    }
  } finally {
    calloc.free(mPtr);
    calloc.free(aPtr);
  }
}

/// Frontera FFI segura con la librería nativa Rust de escritorio.
abstract final class DesktopRustBindings {
  /// Despacha una operación `com.nanoai/automation_store` fuera del hilo UI.
  static Future<Map<String, dynamic>> dispatchStore(
    String method,
    Object? arguments,
  ) {
    final payload = jsonEncode(arguments ?? const <String, dynamic>{});
    return Isolate.run(() => _invokeNativeString(_storeDispatch, method, payload));
  }

  /// Despacha una operación `com.nanoai/speech` hacia Win32/Rust fuera del hilo UI.
  static Future<Map<String, dynamic>> dispatchSpeech(
    String method,
    Object? arguments,
  ) {
    final payload = jsonEncode(arguments ?? const <String, dynamic>{});
    return Isolate.run(
      () => _invokeNativeString(_speechDispatch, method, payload),
    );
  }

  /// Despacha escaneo universal de modelos y sonda de servidores locales en Rust.
  static Future<Map<String, dynamic>> dispatchModels(
    String method,
    Object? arguments,
  ) {
    final payload = jsonEncode(arguments ?? const <String, dynamic>{});
    return Isolate.run(
      () => _invokeNativeString(_modelsDispatch, method, payload),
    );
  }

  /// Lee de forma instantánea el nivel RMS normalizado (`0.0..1.0`) de `waveIn`.
  static double speechRms() => _speechRms().clamp(0.0, 1.0).toDouble();

  /// Lee métricas reales de memoria y CPU Windows vía `sysinfo`.
  static Future<Map<String, dynamic>> metricsJson() => Isolate.run(() {
    final ptr = _metricsJson();
    if (ptr == nullptr) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(ptr.toDartString());
      return decoded is Map<String, dynamic>
          ? decoded
          : Map<String, dynamic>.from(decoded as Map);
    } finally {
      _freeString(ptr);
    }
  });

  /// Captura pantalla principal como `[w_le, h_le, BGRA...]` escalado a [maxDim].
  static Future<Uint8List?> captureScreenBgra({int maxDim = 1024}) =>
      Isolate.run(() {
        final lenPtr = calloc<Size>();
        try {
          final ptr = _captureScreenBgra(maxDim, lenPtr);
          final len = lenPtr.value;
          if (ptr == nullptr || len <= 8) {
            if (ptr != nullptr) _freeBytes(ptr, len);
            return null;
          }
          try {
            return Uint8List.fromList(ptr.asTypedList(len));
          } finally {
            _freeBytes(ptr, len);
          }
        } finally {
          calloc.free(lenPtr);
        }
      });

  /// Cierra de forma determinista recursos COM/Win32 nativos al salir de la app.
  static void shutdown() => _shutdown();
}
