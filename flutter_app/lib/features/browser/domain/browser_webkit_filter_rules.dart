import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_adblock_catalog.dart';

/// Conserva el JSON de Brave, incluidas excepciones y propiedades de WebKit.
/// Solo se entrega a iOS/macOS: Android evalúa las reglas con el motor Rust.
final class BrowserWebkitFilterRule extends ContentBlocker {
  BrowserWebkitFilterRule(this.rule)
    : super(
        trigger: ContentBlockerTrigger(urlFilter: '.*'),
        action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
      );

  final Map<String, dynamic> rule;

  /// Evita perder campos que el modelo del plugin todavía no representa.
  @override
  Map<String, Map<String, dynamic>> toMap() => {
    'trigger': Map<String, dynamic>.from(rule['trigger'] as Map),
    'action': Map<String, dynamic>.from(rule['action'] as Map),
  };
}

/// Snapshot nativo actualizado antes de notificar a las WebViews vivas.
abstract final class BrowserWebkitFilterRules {
  static List<ContentBlocker> current = const [];

  /// Abre WebKit con filtros locales y ocultación CSS nativa mientras compila EasyList.
  static List<Map<String, dynamic>> essential() => [
    for (final domain in BrowserAdblockCatalog.blockedDomains)
      _block('^https?://([^:/]+\\.)?${RegExp.escape(domain)}[:/]'),
    ...youTubeAds(),
    cosmeticHideRule(),
  ];

  /// Regla nativa WebKit (`css-display-none`) que oculta contenedores de anuncios sin esperar a JS.
  static Map<String, dynamic> cosmeticHideRule() => {
    'trigger': {'url-filter': '.*'},
    'action': {
      'type': 'css-display-none',
      'selector': BrowserAdblockCatalog.cosmeticSelectors,
    },
  };

  /// Filtra rutas publicitarias específicas sin interceptar el CDN ni el API del vídeo.
  static List<Map<String, dynamic>> youTubeAds() => [
    for (final route in [
      'api/stats/ads',
      'pagead/',
      'get_midroll_info',
      'ytcs/adinteraction',
    ])
      for (final host in ['youtube.com', 'youtube-nocookie.com'])
        _block('^https?://([^:/]+\\.)?${RegExp.escape(host)}/$route'),
  ];

  /// Mantiene los filtros sencillos compatibles con el compilador de WebKit.
  static Map<String, dynamic> _block(String pattern) => {
    'trigger': {'url-filter': pattern},
    'action': {'type': 'block'},
  };
}
