// nano_ios_wda_qa_driver.dart — Driver iOS (Host y On-Device) para [NanoQaStepRunner].
//
// QUÉ HACE:
// Implementa [NanoQaExtendedDriver] sobre WebDriverAgent (XML AX + gestos táctiles + PNG),
// permitiendo ejecutar exactamente las mismas suites de `Estudio QA` en iPhone físico o
// simulador tanto desde host (`pymobiledevice3` forward) como on-device (`127.0.0.1:8100`).
//
// CÓMO FUNCIONA:
// Combina [NanoWdaHttpClient] y [NanoWdaXmlParser], guardando evidencia PNG atómica en
// disco temporal cuando `NanoQaStepRunner` registra un fallo o solicita un `snapshot`.
//
// POR QUÉ EXISTE:
// Entrega paridad real iOS sobre el mismo contrato DIP de Android sin duplicar la lógica
// del runner ni las reglas de seguridad (< 185 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

import 'nano_qa_driver.dart';
import 'nano_qa_screen_diff.dart';
import 'nano_wda_http_client.dart';
import 'nano_wda_xml_parser.dart';

/// Adaptador iOS unificado para ejecución determinista QA sobre WebDriverAgent.
final class NanoIosWdaQaDriver implements NanoQaExtendedDriver {
  NanoIosWdaQaDriver({
    String baseUrl = 'http://127.0.0.1:8100',
    NanoWdaHttpClient? client,
    String? evidenceDirPath,
  })  : _wda = client ?? NanoWdaHttpClient(baseUrl: baseUrl),
        _evidenceDirPath = evidenceDirPath;

  final NanoWdaHttpClient _wda;
  final String? _evidenceDirPath;

  /// Verifica conectividad real con el endpoint WDA configurado.
  Future<bool> isAvailable() => _wda.isReachable();

  /// Libera el cliente HTTP subyacente.
  void dispose() => _wda.dispose();

  @override
  Future<bool> openApp(String appOrPackage) => _wda.launchApp(appOrPackage.trim());

  @override
  Future<bool> closeApp(String appOrPackage) => _wda.terminateApp(appOrPackage.trim());

  @override
  Future<bool> openUrl(String url) => _wda.openUrl(url.trim());

  @override
  Future<Map<String, dynamic>?> takeSnapshot() async {
    final xml = await _wda.fetchSourceXml();
    if (xml == null) return null;
    return NanoWdaXmlParser.parseSnapshot(xml);
  }

  @override
  Future<bool> tapText(String text) async {
    final snap = await takeSnapshot();
    if (snap == null) return false;
    final pt = NanoWdaXmlParser.findCenter(snap, text: text);
    if (pt == null) return false;
    return _wda.tapAt(pt.$1, pt.$2);
  }

  @override
  Future<bool> tapById(String resourceId) async {
    final snap = await takeSnapshot();
    if (snap == null) return false;
    final pt = NanoWdaXmlParser.findCenter(snap, resourceId: resourceId);
    if (pt == null) return false;
    return _wda.tapAt(pt.$1, pt.$2);
  }

  @override
  Future<bool> typeText(String text) => _wda.typeKeys(text);

  @override
  Future<bool> clearText() => _wda.typeKeys('\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b');

  @override
  Future<bool> swipe(String direction) {
    return switch (direction.trim().toLowerCase()) {
      'down' => _wda.drag(fromX: 195, fromY: 220, toX: 195, toY: 620),
      'left' => _wda.drag(fromX: 330, fromY: 420, toX: 60, toY: 420),
      'right' => _wda.drag(fromX: 60, fromY: 420, toX: 330, toY: 420),
      _ => _wda.drag(fromX: 195, fromY: 620, toX: 195, toY: 220),
    };
  }

  @override
  Future<bool> pressBack() async {
    // Intenta botón estándar de barra de navegación; si no existe, usa gesto edge-swipe iOS.
    if (await tapText('Back') || await tapText('Atrás')) return true;
    return _wda.drag(fromX: 5, fromY: 420, toX: 240, toY: 420, durationSeconds: 0.25);
  }

  @override
  Future<bool> isTextVisible(String text) async {
    final snap = await takeSnapshot();
    return snap != null && NanoWdaXmlParser.findCenter(snap, text: text) != null;
  }

  @override
  Future<bool> isIdVisible(String resourceId) async {
    final snap = await takeSnapshot();
    return snap != null && NanoWdaXmlParser.findCenter(snap, resourceId: resourceId) != null;
  }

  @override
  Future<bool> waitForVisible(String text, {int timeoutMs = 5000}) async {
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      if (await isTextVisible(text)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  @override
  Future<bool> waitForPackage(String packageName, {int timeoutMs = 5000}) async {
    final needle = packageName.trim().toLowerCase();
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      final snap = await takeSnapshot();
      final pkg = (snap?['package'] ?? '').toString().trim().toLowerCase();
      if (pkg.isNotEmpty && (pkg == needle || pkg.contains(needle))) return true;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return false;
  }

  @override
  Future<bool> waitForIdle({int timeoutMs = 1500}) async {
    final before = await takeSnapshot();
    await Future<void>.delayed(Duration(milliseconds: timeoutMs.clamp(200, 1500)));
    final after = await takeSnapshot();
    return !NanoQaScreenDiff.compare(before, after).screenChanged;
  }

  @override
  Future<bool> scrollToText(String text, {String direction = 'up', int maxScrolls = 5}) async {
    for (var i = 0; i <= maxScrolls; i++) {
      if (await isTextVisible(text)) return true;
      if (i == maxScrolls) break;
      await swipe(direction);
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  @override
  Future<bool> submitInput({String expectedPackage = ''}) => _wda.typeKeys('\n');

  @override
  Future<bool> tapAt(int x, int y) => _wda.tapAt(x, y);

  @override
  Future<bool> longPressAt(int x, int y, {int durationMs = 600}) =>
      _wda.longPressAt(x, y, durationSeconds: (durationMs / 1000.0).clamp(0.3, 3.0));

  @override
  Future<bool> delay({int timeoutMs = 1000}) async {
    await Future<void>.delayed(Duration(milliseconds: timeoutMs.clamp(50, 30000)));
    return true;
  }

  @override
  Future<({Map<String, dynamic>? snapshot, String? evidencePath})> captureEvidenceSnapshot({
    String prefix = 'qa_ios',
  }) async {
    final snap = await takeSnapshot();
    final b64 = await _wda.fetchScreenshotBase64();
    if (b64 == null) return (snapshot: snap, evidencePath: null);
    try {
      final dir = Directory(_evidenceDirPath ?? Directory.systemTemp.path);
      await dir.create(recursive: true);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final outPath = '${dir.path}${Platform.pathSeparator}${prefix}_$ts.png';
      final tmp = File('$outPath.tmp');
      await tmp.writeAsBytes(base64Decode(b64), flush: true);
      final saved = await tmp.rename(outPath);
      return (snapshot: snap, evidencePath: saved.path);
    } catch (_) {
      return (snapshot: snap, evidencePath: null);
    }
  }
}
