/// QUÉ HACE: Canal unificado de `com.nanoai/automation_store` multiplataforma.
/// CÓMO FUNCIONA: En Windows delega a Rust FFI (`DesktopAutomationStoreBridge`); en móvil a MethodChannel.
/// POR QUÉ: Evita duplicar `if (Platform.isWindows)` en los 7 clientes de almacenamiento.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../../../../core/platform/desktop_automation_store_bridge.dart';

/// Fachada drop-in compatible con `MethodChannel` para `com.nanoai/automation_store`.
final class AutomationStoreChannel {
  const AutomationStoreChannel();

  static const _native = MethodChannel('com.nanoai/automation_store');

  bool get _useDesktopRust => !kIsWeb && Platform.isWindows;

  Future<T?> invokeMethod<T>(String method, [Object? arguments]) =>
      _useDesktopRust
          ? DesktopAutomationStoreBridge.invokeMethod<T>(method, arguments)
          : _native.invokeMethod<T>(method, arguments);

  Future<List<T>?> invokeListMethod<T>(String method, [Object? arguments]) =>
      _useDesktopRust
          ? DesktopAutomationStoreBridge.invokeListMethod<T>(method, arguments)
          : _native.invokeListMethod<T>(method, arguments);

  Future<Map<K, V>?> invokeMapMethod<K, V>(
    String method, [
    Object? arguments,
  ]) => _useDesktopRust
      ? DesktopAutomationStoreBridge.invokeMapMethod<K, V>(method, arguments)
      : _native.invokeMapMethod<K, V>(method, arguments);
}
