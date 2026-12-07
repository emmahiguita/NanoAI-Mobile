import 'ui_semantic_contracts.dart';
import 'ui_semantic_models.dart';

/// QUÉ HACE: Contiene las reglas multifactoriales para distinguir campos de
///   contraseña, barras de búsqueda, cajas de escritura de chat y campos genéricos.
/// CÓMO FUNCIONA: Combina 4 factores (ID técnico, tipo/capacidades Android,
///   posición relativa en viewport y contexto de botones vecinos como Enviar/Limpiar).
/// POR QUÉ EXISTE: Elimina la confusión entre buscar un contacto y escribir un
///   mensaje en WhatsApp, Telegram, Instagram, Gmail y cualquier app Android.

/// Regla de seguridad máxima: bloquea campos de contraseña para escritura automática.
final class PasswordInputRule implements UiNodeScoringRule {
  const PasswordInputRule();

  static final _passRe = RegExp(
    r'\b(password|contrase[nñ]a|clave|pin|passcode|c[oó]digo\s+de\s+acceso)\b',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (!node.password && !(node.isEditableLike && _passRe.hasMatch('${node.id} ${node.combinedLabel}'))) {
      return null;
    }
    return const UiRoleScore(
      role: UiComponentRole.passwordInput,
      confidence: 1.0,
      signals: ['password_guard'],
    );
  }
}

/// Regla multifactorial para detectar barras o botones de búsqueda superiores.
final class SearchBarRule implements UiNodeScoringRule {
  const SearchBarRule();

  static final _searchIdRe = RegExp(
    r'(search_src_text|search_input|search_bar|my_search_bar|search_text|menuitem_search|action_search|url_bar|omnibox)',
    caseSensitive: false,
  );
  static final _searchTextRe = RegExp(
    r'\b(buscar|search|meta\s+ai|consultar|buscar\s+en|nombre\s+n[uú]mero|name\s+number)\b',
    caseSensitive: false,
  );
  static final _composerIdRe = RegExp(
    r'(entry|composer|message_input|chat_input|reply_input)',
    caseSensitive: false,
  );

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.password || _composerIdRe.hasMatch(node.id)) return null;
    if (!node.isEditableLike && !node.clickable) return null;

    var pts = 0.0;
    final signals = <String>[];
    final relTop = context.viewport.relTop(node.bounds);

    if (_searchIdRe.hasMatch(node.id)) {
      pts += 0.55;
      signals.add('search_id');
    }
    if (_searchTextRe.hasMatch(node.combinedLabel)) {
      pts += 0.35;
      signals.add('search_label');
    }
    if (relTop <= 0.22) {
      pts += node.isEditableLike ? 0.35 : 0.15;
      signals.add('top_zone');
    } else if (relTop > 0.45) {
      pts -= 0.40;
    }
    if (context.hasNearbyRole(UiComponentRole.clearButton, node.bounds)) {
      pts += 0.25;
      signals.add('nearby_clear_btn');
    }

    if (pts < 0.50) return null;
    return UiRoleScore(
      role: UiComponentRole.searchBar,
      confidence: pts.clamp(0.50, 0.99),
      signals: signals,
    );
  }
}

/// Regla multifactorial para detectar cajas de escritura de mensaje (composer).
final class MessageComposerRule implements UiNodeScoringRule {
  const MessageComposerRule();

  static final _composerIdRe = RegExp(
    r'(:id/entry$|composer|message_input|chat_input|comment_input|reply_edit|text_input_message)',
    caseSensitive: false,
  );
  static final _composerHintRe = RegExp(
    r'\b(mensaje|message|escribe|escribir|type\s+a\s+message|responder|reply|comentar|comment|enviar\s+mensaje)\b',
    caseSensitive: false,
  );
  static final _searchIdRe = RegExp(r'(search_input|search_src_text|search_bar)', caseSensitive: false);

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.password || !node.isEditableLike || _searchIdRe.hasMatch(node.id)) {
      return null;
    }

    var pts = 0.0;
    final signals = <String>[];
    final relTop = context.viewport.relTop(node.bounds);

    if (_composerIdRe.hasMatch(node.id)) {
      pts += 0.55;
      signals.add('composer_id');
    }
    if (_composerHintRe.hasMatch(node.combinedLabel)) {
      pts += 0.35;
      signals.add('composer_hint');
    }
    if (relTop >= 0.35) {
      pts += 0.30;
      signals.add('lower_half_editor');
    } else {
      pts -= 0.35;
    }
    if (context.hasNearbyRole(UiComponentRole.sendButton, node.bounds, requireRightOf: true) ||
        context.hasNearbyRole(UiComponentRole.voiceRecordButton, node.bounds, requireRightOf: true)) {
      pts += 0.25;
      signals.add('nearby_send_or_mic');
    }

    if (pts < 0.50) return null;
    return UiRoleScore(
      role: UiComponentRole.messageComposer,
      confidence: pts.clamp(0.50, 0.99),
      signals: signals,
    );
  }
}

/// Regla de respaldo para cualquier otro campo editable (formularios, notas, asunto).
final class GenericTextInputRule implements UiNodeScoringRule {
  const GenericTextInputRule();

  @override
  UiRoleScore? score(NormalizedUiNode node, UiLabelingContext context) {
    if (node.password || !node.isEditableLike) return null;
    return const UiRoleScore(
      role: UiComponentRole.textInput,
      confidence: 0.48,
      signals: ['generic_editable'],
    );
  }
}
