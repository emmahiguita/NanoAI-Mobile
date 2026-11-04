/// OcrPerceptionSource (A9) — lectura visual de texto como fallback.
///
/// Captura (crop o full-screen) → OCR → matching → PerceptionResult. NO ejecuta
/// taps, NO produce ToolCall ni CandidateAction. El texto OCR es OBSERVACIÓN
/// NO CONFIABLE.
library;

import '../semantic/nano_ui_object.dart';
import '../semantic/semantic_role.dart';
import 'ocr_contracts.dart';
import 'perception_contracts.dart';
import 'perception_result.dart';
import 'perception_source.dart';
import 'vision_contracts.dart' show toScreenAbsolute;

class OcrPerceptionSource implements PerceptionSource {
  OcrPerceptionSource(this._imageProvider, this._backend);

  final ScreenImageProvider _imageProvider;
  final OcrBackend _backend;

  int ocrCalls = 0;
  int targetedCalls = 0;
  int fullScreenCalls = 0;

  /// Prioriza texto exacto y conserva la ambig?edad de coincidencias repetidas.
  @override
  Future<PerceptionResult> perceive(
    PerceptionRequest request,
    PerceptionBudget budget,
  ) async {
    if (budget.maxOcrCalls <= 0) {
      return const PerceptionInsufficient(
        reason: 'Presupuesto OCR agotado.',
        recommendedSource: PerceptionEvidenceSource.vision,
      );
    }
    final region = request.region;
    final fullScreen = region == null;
    final img = await _imageProvider.capture(region: region);
    if (!img.captured || img.image == null) {
      return PerceptionUnavailable(
        img.error ?? 'Captura de pantalla no disponible.',
      );
    }
    ocrCalls++;
    if (fullScreen) {
      fullScreenCalls++;
    } else {
      targetedCalls++;
    }

    final ocr = await _backend.recognize(OcrRequest(image: img.image!));
    if (ocr.observations.isEmpty) {
      return const PerceptionInsufficient(
        reason: 'OCR sin texto reconocido.',
        recommendedSource: PerceptionEvidenceSource.vision,
      );
    }

    String normalize(String value) =>
        value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final concept = normalize(request.targetConcept);
    final exact = ocr.observations
        .where((observation) => normalize(observation.text) == concept)
        .toList();
    final matches = concept.isEmpty
        ? <OcrObservation>[]
        : exact.isNotEmpty
        ? exact
        : ocr.observations.where((observation) {
            final text = normalize(observation.text);
            return ' $text '.contains(' $concept ');
          }).toList();
    matches.sort((a, b) => b.confidence.compareTo(a.confidence));
    if (matches.isEmpty) {
      return const PerceptionInsufficient(
        reason: 'OCR no coincide con el concepto.',
        recommendedSource: PerceptionEvidenceSource.vision,
      );
    }

    final best = matches.first;
    if (best.confidence < request.minimumConfidence) {
      return PerceptionInsufficient(
        reason:
            'Confianza OCR insuficiente (${best.confidence} < '
            '${request.minimumConfidence}).',
        recommendedSource: PerceptionEvidenceSource.vision,
      );
    }
    // A15.6: transformar bounds imageRelative → screenAbsolute. El OCR opera
    // sobre el crop (region) o full-screen; el motor necesita coordenadas
    // absolutas de pantalla (sin ambigüedad de espacio).
    final origin = img.image!.bounds;
    NanoUiObject asObject(OcrObservation observation) {
      final absoluteBounds = toScreenAbsolute(observation.bounds, origin);
      // Objeto virtual: bounds absolutos + texto OCR. El role NO se inventa.
      return NanoUiObject(
        id:
            'ocr:${absoluteBounds.left}:${absoluteBounds.top}:'
            '${absoluteBounds.right}:${absoluteBounds.bottom}',
        role: SemanticRole.unknown,
        label: observation.text,
        text: observation.text,
        description: '',
        bounds: absoluteBounds,
        enabled: true,
        visible: true,
        clickable: false,
        editable: false,
        scrollable: false,
        checked: false,
        focusable: false,
        focused: false,
        nativeClass: '',
        resourceId: '',
        parentId: null,
        confidence: observation.confidence,
        evidence: const [SemanticEvidenceSource.textHeuristic],
        sourceIndex: -1,
      );
    }

    final virtual = asObject(best);
    final candidates = <String, NanoUiObject>{virtual.id: virtual};
    for (final match in matches.skip(1)) {
      if (match.confidence < request.minimumConfidence) break;
      final candidate = asObject(match);
      candidates.putIfAbsent(candidate.id, () => candidate);
    }
    if (candidates.length > 1) {
      return PerceptionAmbiguous(
        candidates: candidates.values.toList(growable: false),
        reason: 'OCR encontr? el objetivo en varias posiciones.',
        evidence: const [],
      );
    }
    return PerceptionResolved(
      object: virtual,
      confidence: best.confidence,
      evidence: [
        PerceptionEvidence(
          source: PerceptionEvidenceSource.ocr,
          reference: best.text,
          confidence: best.confidence,
        ),
      ],
    );
  }
}
