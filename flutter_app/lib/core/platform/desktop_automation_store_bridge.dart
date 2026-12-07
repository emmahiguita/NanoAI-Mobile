/// QUÉ HACE: Adaptador tipado del store de automatización para Windows sobre Rust FFI.
/// CÓMO FUNCIONA: Traduce el envelope JSON de `nano_desktop_runtime` a los tipos MethodChannel.
/// POR QUÉ: Garantiza persistencia real sin alterar contratos de clientes ni lanzar excepciones.
library;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show PlatformException;

import 'desktop_rust_bindings.dart';

/// Puente único de `com.nanoai/automation_store` en escritorio Windows.
abstract final class DesktopAutomationStoreBridge {
  static Future<dynamic> invoke(String method, [Object? arguments]) async {
    final envelope = await DesktopRustBindings.dispatchStore(method, arguments);
    if (envelope['ok'] != true) {
      final code = '${envelope['code'] ?? 'STORE_ERR'}';
      final error = '${envelope['error'] ?? 'Error desconocido'}';
      debugPrint('[desktop-store] $method falló ($code): $error');
      throw PlatformException(code: code, message: error);
    }
    return envelope['result'];
  }

  static Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    final raw = await invoke(method, arguments);
    if (raw == null) return null;
    if (raw is T) return raw;
    if (T == bool) return (raw == true) as T;
    if (T == int && raw is num) return raw.toInt() as T;
    if (T == double && raw is num) return raw.toDouble() as T;
    if (T == String) return '$raw' as T;
    return raw as T?;
  }

  static Future<List<T>?> invokeListMethod<T>(
    String method, [
    Object? arguments,
  ]) async {
    final raw = await invoke(method, arguments);
    if (raw == null) return null;
    if (raw is! List) return const [];
    return raw.map((item) => _coerceItem<T>(item)).toList();
  }

  static Future<Map<K, V>?> invokeMapMethod<K, V>(
    String method, [
    Object? arguments,
  ]) async {
    final raw = await invoke(method, arguments);
    if (raw == null) return null;
    if (raw is! Map) return null;
    return raw.map((k, v) => MapEntry(k as K, v as V));
  }

  static T _coerceItem<T>(Object? item) {
    if (item is T) return item;
    if (item is Map) return Map<dynamic, dynamic>.from(item) as T;
    return item as T;
  }
}
