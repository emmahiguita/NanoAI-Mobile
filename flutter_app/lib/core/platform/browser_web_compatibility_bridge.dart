import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Puente mÃ­nimo con Android para capacidades que WebView no expone en Dart.
class BrowserWebCompatibilityBridge {
  const BrowserWebCompatibilityBridge();

  static const _channel = MethodChannel('com.nanoai/browser_compatibility');
  static const _iosPermissions = MethodChannel('com.nanoai/device_permissions');

  /// Cambia juntos el User-Agent clÃ¡sico y sus Client Hints antes de navegar.
  Future<bool> setDesktopIdentity(
    InAppWebViewController controller, {
    required bool enabled,
    bool forceMobileLayout = false,
  }) async {
    try {
      final viewId = controller.getViewId()?.toString();
      if (viewId == null || viewId.isEmpty) return false;
      return await _channel.invokeMethod<bool>('setDesktopIdentity', {
            'viewId': viewId,
            'enabled': enabled,
            'forceMobileLayout': forceMobileLayout,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Solicita al sistema solo cÃ¡mara/micrÃ³fono pedidos por la pÃ¡gina aprobada.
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
      return await _channel.invokeMethod<bool>('requestMediaPermissions', {
            'camera': camera,
            'microphone': microphone,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Usa la autorización de iOS tras la aprobación del origen web.
  Future<bool> _requestIosPermission(String permission) async =>
      await _iosPermissions.invokeMethod<bool>('requestPermission', {
        'permission': permission,
      }) ??
      false;
}
