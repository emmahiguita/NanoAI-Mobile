// nano_qa_recorder_mapper.dart — Traductor puro de eventos nativos grabados a pasos QA.
//
// QUÉ HACE:
// Convierte cada evento del buffer nativo (`write`, `tap`, `long_press`, `scroll`, `checkpoint`,
// `screen`) en pasos ejecutables [NanoQaStep] priorizando selectores semánticos y aserciones reales.
//
// CÓMO FUNCIONA:
// Evita IDs genéricos de listas (`android:id/title`), parametriza contraseñas (`{{clave_N}}`),
// usa `waitForVisible` en pantallas con texto real para impedir falsos positivos y cae a `tapAt`
// solo cuando no existe selector textual ni resourceId único.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_recorder_bridge.dart` estrictamente bajo 199 líneas (SRP).
library;

import 'nano_qa_models.dart';

/// Mapeador sin estado de eventos capturados por `FlowScanStepBuffer`.
abstract final class NanoQaRecorderMapper {
  static const _genericListIds = {
    'android:id/title',
    'android:id/text1',
    'android:id/text2',
    'android:id/summary',
    'android:id/icon',
  };

  /// Traduce un evento crudo del servicio de accesibilidad en uno o más [NanoQaStep].
  static List<NanoQaStep> mapEvent(
    Map<dynamic, dynamic> item, {
    required int secretIndex,
  }) {
    final action = (item['action'] ?? '').toString().trim().toLowerCase();
    final resId = (item['resourceId'] ?? item['id'] ?? '').toString().trim();
    final text = (item['text'] ?? item['description'] ?? '').toString().trim();
    final direction = (item['direction'] ?? '').toString().trim().toLowerCase();
    final center = _centerCoords(item['bounds']);
    final requiresInput = item['requiresInput'] == true;

    if (action == 'write' || action == 'type' || action == 'input') {
      final payload = requiresInput
          ? '{{clave_${secretIndex <= 0 ? 1 : secretIndex}}}'
          : (item['value'] ?? text).toString().trim();
      if (payload.isEmpty) return const [];
      return [
        if (resId.isNotEmpty)
          NanoQaStep(action: NanoQaAction.tapById, target: resId)
        else if (center != null)
          NanoQaStep(action: NanoQaAction.tapAt, target: center),
        NanoQaStep(action: NanoQaAction.typeText, value: payload),
      ];
    }
    if (action == 'scroll' || action == 'swipe') {
      final swipeDir = direction == 'up' ? 'down' : 'up';
      return [NanoQaStep(action: NanoQaAction.swipe, value: swipeDir)];
    }
    if (action == 'checkpoint') {
      return [
        text.isEmpty
            ? const NanoQaStep(action: NanoQaAction.snapshot)
            : NanoQaStep(action: NanoQaAction.waitForVisible, target: text),
      ];
    }
    if (action == 'screen') {
      final cls = (item['className'] ?? '').toString().split('.').last;
      final isMeaningfulText = text.length >= 3 && !text.toLowerCase().endsWith('.com');
      if (isMeaningfulText) {
        return [
          NanoQaStep(
            action: NanoQaAction.waitForVisible,
            target: text,
            timeoutMs: 6000,
            description: 'Verifica pantalla ($cls): $text',
          ),
        ];
      }
      return [
        NanoQaStep(
          action: NanoQaAction.waitForIdle,
          timeoutMs: 1500,
          description: 'Transición: $cls',
        ),
      ];
    }
    if (action == 'long_press') {
      return center == null ? const [] : [NanoQaStep(action: NanoQaAction.longPress, target: center)];
    }
    if (action == 'tap' || action == 'click') {
      if (_isGenericListId(resId) && text.isNotEmpty) {
        return [NanoQaStep(action: NanoQaAction.tapText, target: text)];
      }
      if (resId.isNotEmpty) return [NanoQaStep(action: NanoQaAction.tapById, target: resId)];
      if (text.isNotEmpty) return [NanoQaStep(action: NanoQaAction.tapText, target: text)];
      if (center != null) return [NanoQaStep(action: NanoQaAction.tapAt, target: center)];
    }
    return const [];
  }

  static bool _isGenericListId(String resId) {
    if (resId.isEmpty) return false;
    final lower = resId.toLowerCase();
    if (_genericListIds.contains(lower)) return true;
    return lower.endsWith(':id/title') ||
        lower.endsWith(':id/label') ||
        lower.endsWith(':id/name') ||
        lower.endsWith(':id/summary');
  }

  static String? _centerCoords(dynamic bounds) {
    if (bounds is! List || bounds.length < 4) return null;
    final cx = ((bounds[0] as num).toInt() + (bounds[2] as num).toInt()) ~/ 2;
    final cy = ((bounds[1] as num).toInt() + (bounds[3] as num).toInt()) ~/ 2;
    return (cx > 0 && cy > 0) ? '$cx,$cy' : null;
  }
}
