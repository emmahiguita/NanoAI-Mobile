// browser_devtools_element_model.dart — Modelos de Elementos DOM, Estilos y Cookies nativas.
//
// QUÉ HACE:
// Modela nodos jerárquicos del DOM vivo, elementos inspeccionados con estilos CSS
// computados + Box Model y entradas reales de cookies nativas (incluyendo HttpOnly).
//
// CÓMO FUNCIONA:
// Provee clases inmutables puras deserializadas desde el puente JS/Nativo del WebView.
//
// POR QUÉ EXISTE:
// Separa las estructuras de Elements y Application Storage de la telemetría de red (< 199 líneas).
library;

/// Nodo resumido del árbol jerárquico DOM vivo de la página.
class BrowserDomNodeSummary {
  const BrowserDomNodeSummary({
    required this.selector,
    required this.tag,
    required this.depth,
    this.id = '',
    this.classes = '',
    this.attrsSummary = '',
    this.textPreview = '',
    this.childCount = 0,
  });

  final String selector;
  final String tag;
  final int depth;
  final String id;
  final String classes;
  final String attrsSummary;
  final String textPreview;
  final int childCount;

  /// Etiqueta compacta estilo Chrome DevTools (`div#app.container`).
  String get compactLabel {
    final idPart = id.isEmpty ? '' : '#$id';
    final clsPart = classes.isEmpty
        ? ''
        : '.${classes.trim().split(RegExp(r'\s+')).take(2).join('.')}';
    return '<$tag$idPart$clsPart>';
  }
}

/// Elemento DOM inspeccionado en tiempo real con Box Model y `getComputedStyle`.
class BrowserInspectedElement {
  const BrowserInspectedElement({
    required this.selector,
    required this.xpath,
    required this.tag,
    this.id = '',
    this.classes = '',
    this.width = 0,
    this.height = 0,
    this.top = 0,
    this.left = 0,
    this.margin = '0',
    this.border = '0',
    this.padding = '0',
    this.attributes = const {},
    this.computedStyles = const {},
    this.innerText = '',
    this.outerHtml = '',
  });

  final String selector;
  final String xpath;
  final String tag;
  final String id;
  final String classes;
  final double width;
  final double height;
  final double top;
  final double left;
  final String margin;
  final String border;
  final String padding;
  final Map<String, String> attributes;
  final Map<String, String> computedStyles;
  final String innerText;
  final String outerHtml;

  /// Deserializa un mapa JSON proveniente del selector visual o del árbol DOM.
  factory BrowserInspectedElement.fromJson(Map<dynamic, dynamic> map) {
    Map<String, String> strMap(dynamic raw) => raw is Map
        ? raw.map((k, v) => MapEntry('$k', '$v'))
        : const <String, String>{};
    return BrowserInspectedElement(
      selector: '${map['selector'] ?? ''}',
      xpath: '${map['xpath'] ?? ''}',
      tag: '${map['tag'] ?? 'div'}'.toLowerCase(),
      id: '${map['id'] ?? ''}',
      classes: '${map['classes'] ?? ''}',
      width: (map['width'] as num?)?.toDouble() ?? 0,
      height: (map['height'] as num?)?.toDouble() ?? 0,
      top: (map['top'] as num?)?.toDouble() ?? 0,
      left: (map['left'] as num?)?.toDouble() ?? 0,
      margin: '${map['margin'] ?? '0px'}',
      border: '${map['border'] ?? '0px'}',
      padding: '${map['padding'] ?? '0px'}',
      attributes: strMap(map['attributes']),
      computedStyles: strMap(map['styles']),
      innerText: '${map['innerText'] ?? ''}',
      outerHtml: '${map['outerHtml'] ?? ''}',
    );
  }
}

/// Entrada estructurada de consola JS o motor nativo Chromium/WebKit.
class BrowserConsoleEntry {
  const BrowserConsoleEntry({
    required this.level,
    required this.message,
    required this.timestampMs,
    this.source = '',
  });

  final String level;
  final String message;
  final int timestampMs;
  final String source;

  bool get isError => level == 'ERROR' || level == 'ERR' || level == 'REJ';
  bool get isWarn => level == 'WARN' || level == 'WARNING';

  String get formattedLine => '[$level] $message'
      '${source.isNotEmpty ? ' ($source)' : ''}';
}

/// Cookie real obtenida desde `CookieManager` nativo del motor WebView.
class BrowserCookieEntry {
  const BrowserCookieEntry({
    required this.name,
    required this.value,
    this.domain = '',
    this.path = '/',
    this.isHttpOnly = false,
    this.isSecure = false,
    this.sameSite = '',
  });

  final String name;
  final String value;
  final String domain;
  final String path;
  final bool isHttpOnly;
  final bool isSecure;
  final String sameSite;
}
