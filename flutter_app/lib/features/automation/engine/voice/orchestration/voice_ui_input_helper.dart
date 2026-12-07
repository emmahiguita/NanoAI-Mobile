/// Helpers de escritura y envío sobre nodos editables de AccessibilityService.
///
/// QUÉ HACE: encuentra la barra de escritura visible (chat o búsqueda), asegura el
/// foco, escribe el texto con `agentInputTextAtTarget` y pulsa el botón Enviar.
/// CÓMO FUNCIONA: lee `agentDumpSnapshot()`, delega la elección del campo en
/// [VoiceUiEditableFinder] y reintenta solo cuando el texto NO quedó aplicado.
/// POR QUÉ EXISTE: el teclado desplaza la barra de escritura y Android rechaza
/// escribir si los `bounds` cambiaron; aquí se re-leen antes de cada intento.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import '../../../../../core/services/nano_runtime_api.dart';
import 'voice_ui_editable_finder.dart';
import 'voice_ui_input_keywords.dart';

abstract final class VoiceUiInputHelper {
  /// Pulsa el botón Enviar real en cualquier app; si no existe, usa la acción IME.
  /// Hasta 4 lecturas (≈1 s) porque el botón aparece tras escribir el texto.
  static Future<bool> sendInActiveChat() async {
    for (var attempt = 0; attempt < 4; attempt++) {
      final bounds = _findSendButton(await _nodes());
      if (bounds != null && await _tapSendBounds(bounds)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final ime = await NanoRuntimeApi.instance.agentSubmitFocusedInput();
    return ime?['ok'] == true;
  }

  /// Escribe [text] en la barra activa asegurando foco, bounds reales y sin duplicar.
  static Future<bool> typeInActiveField(String text) async {
    var target = await _probeEditableNode(attempts: 3);
    // Algunas apps muestran un placeholder "Mensaje" no editable hasta tocarlo.
    if (target == null && await _tapBottomComposePlaceholder()) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      target = await _probeEditableNode(attempts: 3);
    }
    // Sin nodo visible: último recurso, escribir en el cursor IME activo.
    if (target == null) return _writeAtCursor(text, 'cursor-rescue');
    if (!target.focused) target = await _focusAndRefresh(target);

    // Texto previo del editor: permite saber si un fallo "incierto" sí escribió.
    final before = VoiceUiEditableFinder.focusedEditableText(await _nodes());
    var ok = await _writeAt(text, target);
    if (!ok && await _alreadyLanded(text, before)) return true;
    if (!ok) {
      target = await _focusAndRefresh(target);
      ok = await _writeAt(text, target);
      if (!ok && await _alreadyLanded(text, before)) return true;
    }
    if (!ok) ok = await _writeAtCursor(text, 'final-cursor');
    debugPrint(
      '[voice-ui] typeInActiveField id=${target.resId} '
      'bounds=${target.bounds} focused=${target.focused} ok=$ok',
    );
    return ok;
  }

  /// Convierte `bounds` crudos a `[l, t, r, b]` (API pública usada por otros módulos).
  static List<int>? parseBounds(Object? raw) => VoiceUiEditableFinder.parseBounds(raw);

  /// Toca el centro del rectángulo [b].
  static Future<bool> tapBounds(List<int> b) =>
      NanoRuntimeApi.instance.agentTapAt((b[0] + b[2]) ~/ 2, (b[1] + b[3]) ~/ 2);

  /// Nodos del snapshot actual (lista vacía si el servicio no responde).
  static Future<List<dynamic>> _nodes() async {
    final nodes = (await NanoRuntimeApi.instance.agentDumpSnapshot())?['nodes'];
    return nodes is List ? nodes : const [];
  }

  /// Escribe sobre el editor exacto (id + bounds). Android revalida ambos antes de escribir.
  static Future<bool> _writeAt(String text, EditableCandidate t) => NanoRuntimeApi.instance
      .agentInputTextAtTarget(text, targetResourceId: t.resId, targetBounds: t.bounds);

  /// `[0,0,0,0]` es el contrato nativo para "escribe en el cursor IME enfocado".
  static Future<bool> _writeAtCursor(String text, String reason) async {
    final ok = await NanoRuntimeApi.instance.agentInputTextAtTarget(
      text,
      targetResourceId: '',
      targetBounds: const [0, 0, 0, 0],
    );
    debugPrint('[voice-ui] typeInActiveField $reason ok=$ok');
    return ok;
  }

  /// Bug corregido: Android devuelve `false` también cuando el resultado es incierto
  /// (el texto pudo escribirse). Antes se reintentaba y el mensaje salía duplicado.
  static Future<bool> _alreadyLanded(String text, String before) async {
    final after = VoiceUiEditableFinder.focusedEditableText(await _nodes());
    return after != before && after.contains(text.trim());
  }

  /// Sondea el snapshot [attempts] veces (220 ms entre lecturas) buscando un editable.
  static Future<EditableCandidate?> _probeEditableNode({required int attempts}) async {
    for (var i = 0; i < attempts; i++) {
      final hit = VoiceUiEditableFinder.pickBest(await _nodes());
      if (hit != null) return hit;
      if (i + 1 < attempts) await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    return null;
  }

  /// Toca el editor y re-lee sus bounds hasta verlo enfocado (el teclado lo desplaza).
  static Future<EditableCandidate> _focusAndRefresh(EditableCandidate current) async {
    await tapBounds(current.bounds);
    var best = current;
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      final refreshed = VoiceUiEditableFinder.pickBest(await _nodes());
      if (refreshed != null) {
        best = refreshed;
        if (best.focused) break;
      }
    }
    return best;
  }

  /// Toca un contenedor inferior (y ≥ 1100) con palabras de chat para activar el EditText.
  static Future<bool> _tapBottomComposePlaceholder() async {
    for (final raw in await _nodes()) {
      if (raw is! Map || raw['clickable'] != true) continue;
      final b = parseBounds(raw['bounds']);
      if (b == null || b[1] < 1100) continue;
      final label = '${raw['id'] ?? ''} ${raw['text'] ?? ''} ${raw['desc'] ?? ''}'.toLowerCase();
      if (VoiceUiInputKeywords.composeFields.any(label.contains)) return tapBounds(b);
    }
    return false;
  }

  /// Busca un botón Enviar por id o etiqueta, excluyendo editores y botones de voz.
  /// Prioriza nodos clicables directos y guarda respaldo de iconos hijos no clicables.
  static List<int>? _findSendButton(List<dynamic> nodes) {
    List<int>? iconFallback;
    for (final raw in nodes) {
      if (raw is! Map || raw['visible'] == false || raw['enabled'] == false) continue;
      final type = '${raw['type'] ?? raw['className'] ?? ''}';
      if (raw['editable'] == true || type.contains('EditText')) continue;
      final id = '${raw['id'] ?? raw['resourceId'] ?? ''}'.toLowerCase();
      final desc = '${raw['desc'] ?? raw['description'] ?? raw['text'] ?? ''}'.toLowerCase().trim();
      // Evita grabar una nota de voz en lugar de enviar el texto.
      if (VoiceUiInputKeywords.blockedSendTokens.any((t) => id.contains(t) || desc.contains(t))) {
        continue;
      }
      if (VoiceUiInputKeywords.sendIds.any(id.endsWith) ||
          VoiceUiInputKeywords.sendLabels.contains(desc)) {
        final bounds = parseBounds(raw['bounds']);
        if (bounds == null) continue;
        if (raw['clickable'] == true) return bounds;
        iconFallback ??= bounds;
      }
    }
    return iconFallback;
  }

  /// En botones anchos (ej. Telegram [759..1059]) el icono real está a la derecha:
  /// tocar el centro caería sobre el campo de texto.
  static Future<bool> _tapSendBounds(List<int> b) {
    final width = b[2] - b[0];
    final height = b[3] - b[1];
    final tapX = width > 200
        ? (b[2] - (height ~/ 2)).clamp(b[0] + 4, b[2] - 4)
        : (b[0] + b[2]) ~/ 2;
    return NanoRuntimeApi.instance.agentTapAt(tapX, (b[1] + b[3]) ~/ 2);
  }
}
