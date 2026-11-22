import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

const _asset =
    'package:nanoai/features/browser/infrastructure/browser_brave_bindings.dart';

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Bool)>(
  symbol: 'nano_adblock_load',
  assetId: _asset,
)
external Pointer<Utf8> _load(Pointer<Utf8> rules, bool webkit);

@Native<
  Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)
>(symbol: 'nano_adblock_check', assetId: _asset)
external int _check(
  Pointer<Utf8> url,
  Pointer<Utf8> source,
  Pointer<Utf8> kind,
  Pointer<Utf8> method,
);

@Native<Void Function(Pointer<Utf8>)>(
  symbol: 'nano_adblock_free',
  assetId: _asset,
)
external void _free(Pointer<Utf8> value);

/// Frontera FFI de Brave: compila fuera de la UI y libera cada reserva de memoria.
abstract final class BrowserBraveBindings {
  /// Compila una generación completa antes de publicarla en el motor compartido.
  static Future<List<Map<String, dynamic>>> load(
    String rules, {
    required bool webkit,
  }) => Isolate.run(() {
    final input = rules.toNativeUtf8();
    try {
      final output = _load(input, webkit);
      if (output == nullptr) throw StateError('Brave rechazó los filtros.');
      try {
        return (jsonDecode(output.toDartString()) as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } finally {
        _free(output);
      }
    } finally {
      calloc.free(input);
    }
  });

  /// Consulta sin red; null indica que el motor no está disponible.
  static bool? blocks(String url, String source, String kind, String method) {
    final strings = [
      url,
      source,
      kind,
      method,
    ].map((s) => s.toNativeUtf8()).toList();
    try {
      final result = _check(strings[0], strings[1], strings[2], strings[3]);
      return result < 0 ? null : result == 1;
    } finally {
      for (final value in strings) {
        calloc.free(value);
      }
    }
  }
}
