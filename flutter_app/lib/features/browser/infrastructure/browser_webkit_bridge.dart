import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_shield_settings_patch.dart';

/// Compila primero en Swift y enlaza cada WKWebView antes de permitir navegación.
abstract final class BrowserWebkitBridge {
  static const _channel = MethodChannel('nano/browser_adblock');
  static final _tokens = Expando<String>();
  static final _bound = Expando<bool>();
  static int _nextToken = 0;
  static String? _generation;
  static bool get required => Platform.isIOS;

  /// Solo publica una generación tras confirmación de WKContentRuleListStore.
  static Future<void> prepare(List<Map<String, dynamic>> rules) async {
    if (!required) return;
    final json = jsonEncode(rules);
    final id = 'nano_brave_${sha256.convert(utf8.encode(json))}';
    final ok = await _channel.invokeMethod<bool>('prepare', {
      'id': id,
      'json': json,
    });
    if (ok != true) throw StateError('WebKit no confirmó los filtros.');
    _generation = id;
  }

  /// Identifica la vista en un mundo JS aislado, sin exponer un puente a la página.
  /// Swift conserva una referencia débil para aplicar futuras reglas sin sondear.
  static Future<void> bind(
    InAppWebViewController controller, {
    required bool enabled,
  }) async {
    if (!required) return;
    final id = _generation;
    if (id == null) throw StateError('Faltan reglas WebKit preparadas.');
    final token = _tokens[controller] ??= 'nano_browser_${_nextToken++}';
    if (_bound[controller] != true) {
      await controller.evaluateJavascript(
        source: 'globalThis.__nanoBraveView = ${jsonEncode(token)};',
        contentWorld: ContentWorld.world(name: 'nano_brave'),
      );
    }
    final ok = await _channel
        .invokeMethod<bool>('bind', {'token': token, 'id': id, 'enabled': enabled})
        .timeout(const Duration(seconds: 10));
    if (ok != true) throw StateError('No se pudo proteger el WebView.');
    _bound[controller] = true;
  }

  /// Aplica zoom nativo `WKWebView.pageZoom` en iOS sin romper layouts con CSS transform.
  static Future<void> applyPageZoom(
    InAppWebViewController controller,
    double scale,
  ) async {
    if (!required) return;
    final settings = await controller.getSettings();
    if (settings == null) return;
    settings.pageZoom = scale;
    await controller.setSettings(
      settings: BrowserShieldSettingsPatch(settings),
    );
  }
}
