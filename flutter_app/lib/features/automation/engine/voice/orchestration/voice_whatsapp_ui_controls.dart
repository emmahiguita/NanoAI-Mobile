/// Localizador semántico de botones de navegación (Atrás, Buscar y pestaña Chats) en UI.
///
/// QUÉ HACE: identifica las coordenadas (`bounds`) de los botones `Atrás`, `Buscar`
/// y la pestaña inferior `Chats` en WhatsApp, Telegram y apps compatibles.
/// CÓMO FUNCIONA: delega el etiquetado a [DefaultUiSemanticLabeler] (geometría
/// relativa al viewport real + IDs + contexto de botones vecinos) eliminando
/// umbrales de píxeles fijos que fallan al cambiar resolución u orientación.
/// POR QUÉ EXISTE: mantiene compatibilidad con callers existentes aplicando DIP.
library;

import '../../ui_labeling/ui_semantic_labeler_engine.dart';
import 'voice_whatsapp_ui_matcher.dart';

abstract final class VoiceWhatsAppUiControls {
  static const UiSemanticLabeler _labeler = DefaultUiSemanticLabeler();

  /// Etiquetas accesibles reconocidas para el botón de retroceso superior.
  static const backLabels = <String>{
    'atrás',
    'atras',
    'volver atrás',
    'volver atras',
    'navegar hacia arriba',
    'navigate up',
    'back',
    'go back',
  };

  /// QUÉ HACE: localiza los `bounds` del botón Atrás mediante etiquetado semántico.
  static List<int>? findBackButtonBounds(List<dynamic> nodes) =>
      _labeler.labelScreen(nodes).bestOf(UiComponentRole.backButton)?.bounds;

  /// QUÉ HACE: localiza la barra o lupa de búsqueda superior mediante etiquetado semántico.
  static List<int>? findSearchBarBounds(List<dynamic> nodes) =>
      _labeler.labelScreen(nodes).bestOf(UiComponentRole.searchBar)?.bounds;

  /// QUÉ HACE: ubica la pestaña inferior `Chats` usando zonas relativas al viewport.
  static List<int>? findChatsTabBounds(List<dynamic> nodes) {
    final tabs = _labeler.labelScreen(nodes).allOf(UiComponentRole.navigationTab);
    for (final tab in tabs) {
      final norm = VoiceWhatsAppUiMatcher.normalize(tab.node.primaryLabel);
      if (norm == 'chats' || norm == 'mensajes') return tab.bounds;
    }
    return null;
  }
}
