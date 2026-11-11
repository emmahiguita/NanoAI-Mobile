import 'package:flutter_inappwebview/flutter_inappwebview.dart';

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
}
