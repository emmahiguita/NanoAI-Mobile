// nano_wda_xml_parser.dart — Parser de árbol de accesibilidad iOS (WebDriverAgent XML).
//
// QUÉ HACE:
// Convierte la respuesta `GET /source?format=xml` de WebDriverAgent en un mapa de
// snapshot compatible con `NanoSnapshot` y [NanoQaScreenDiff], extrayendo nodos visibles,
// bundle ID activo y coordenadas exactas `[left, top, right, bottom]`.
//
// CÓMO FUNCIONA:
// Usa `package:xml` (ya presente en `pubspec.yaml`) en lugar de `/source?format=json`,
// evitando los viajes AX por `customActions` en WDA (hasta 3-7x más rápido en iOS).
//
// POR QUÉ EXISTE:
// Comparte el mismo parser determinista entre el modo iOS Host y el modo iOS On-Device
// manteniendo `nano_ios_wda_qa_driver.dart` por debajo de 200 líneas (SRP).
library;

import 'package:xml/xml.dart';

/// Utilidades puras para convertir XML de WebDriverAgent al esquema canónico de Nano.
abstract final class NanoWdaXmlParser {
  static const _clickableTypes = <String>{
    'XCUIElementTypeButton',
    'XCUIElementTypeCell',
    'XCUIElementTypeLink',
    'XCUIElementTypeSwitch',
    'XCUIElementTypeTextField',
    'XCUIElementTypeSecureTextField',
    'XCUIElementTypeSearchField',
    'XCUIElementTypeTab',
    'XCUIElementTypeMenuItem',
  };

  /// Parsea [xmlString] de WDA a un mapa `NanoSnapshot` (`package`, `platform`, `nodes`).
  static Map<String, dynamic> parseSnapshot(String xmlString) {
    if (xmlString.trim().isEmpty) {
      return {'platform': 'ios', 'package': '', 'nodes': const <Map<String, dynamic>>[]};
    }
    try {
      final doc = XmlDocument.parse(xmlString);
      var bundleId = '';
      final nodes = <Map<String, dynamic>>[];

      void visit(XmlElement el, int? parentIndex) {
        final type = el.name.local;
        if (type == 'XCUIElementTypeApplication' && bundleId.isEmpty) {
          bundleId = (el.getAttribute('bundleId') ?? el.getAttribute('name') ?? '').trim();
        }

        final visible = el.getAttribute('visible') != 'false';
        final x = _intAttr(el, 'x');
        final y = _intAttr(el, 'y');
        final w = _intAttr(el, 'width');
        final h = _intAttr(el, 'height');
        final name = (el.getAttribute('name') ?? '').trim();
        final label = (el.getAttribute('label') ?? '').trim();
        final value = (el.getAttribute('value') ?? '').trim();

        int? currentIndex = parentIndex;
        if (visible && w > 0 && h > 0 && (name.isNotEmpty || label.isNotEmpty || value.isNotEmpty || _clickableTypes.contains(type))) {
          currentIndex = nodes.length;
          nodes.add(<String, dynamic>{
            'index': currentIndex,
            'parentIndex': parentIndex,
            'id': name,
            'text': label.isNotEmpty ? label : value,
            'description': name != label ? name : '',
            'hint': value != label ? value : '',
            'type': type,
            'packageName': bundleId,
            'enabled': el.getAttribute('enabled') != 'false',
            'visible': true,
            'clickable': _clickableTypes.contains(type) || el.getAttribute('accessible') == 'true',
            'focused': el.getAttribute('focused') == 'true',
            'bounds': <int>[x, y, x + w, y + h],
          });
        }

        for (final child in el.childElements) {
          visit(child, currentIndex);
        }
      }

      visit(doc.rootElement, null);
      return <String, dynamic>{
        'platform': 'ios',
        'package': bundleId,
        'nodes': nodes,
      };
    } catch (_) {
      return {'platform': 'ios', 'package': '', 'nodes': const <Map<String, dynamic>>[]};
    }
  }

  /// Busca el centro `(x, y)` de un nodo visible por texto/label o identificador en [snapshot].
  static (int, int)? findCenter(
    Map<String, dynamic> snapshot, {
    String? text,
    String? resourceId,
  }) {
    final nodes = snapshot['nodes'];
    if (nodes is! List) return null;
    final textNeedle = (text ?? '').trim().toLowerCase();
    final idNeedle = (resourceId ?? '').trim().toLowerCase();

    Map<String, dynamic>? partialMatch;
    for (final raw in nodes.whereType<Map>()) {
      final map = Map<String, dynamic>.from(raw);
      final t = (map['text'] ?? '').toString().trim().toLowerCase();
      final d = (map['description'] ?? '').toString().trim().toLowerCase();
      final id = (map['id'] ?? '').toString().trim().toLowerCase();

      if (idNeedle.isNotEmpty) {
        if (id == idNeedle) return _center(map);
        if (partialMatch == null && id.contains(idNeedle)) partialMatch = map;
      } else if (textNeedle.isNotEmpty) {
        if (t == textNeedle || d == textNeedle) return _center(map);
        if (partialMatch == null && (t.contains(textNeedle) || d.contains(textNeedle))) {
          partialMatch = map;
        }
      }
    }
    return partialMatch == null ? null : _center(partialMatch);
  }

  static (int, int)? _center(Map<String, dynamic> node) {
    final b = node['bounds'];
    if (b is List && b.length >= 4) {
      final l = (b[0] as num).toInt();
      final t = (b[1] as num).toInt();
      final r = (b[2] as num).toInt();
      final bm = (b[3] as num).toInt();
      if (r > l && bm > t) return ((l + r) ~/ 2, (t + bm) ~/ 2);
    }
    return null;
  }

  static int _intAttr(XmlElement el, String attr) =>
      double.tryParse(el.getAttribute(attr) ?? '')?.round() ?? 0;
}
