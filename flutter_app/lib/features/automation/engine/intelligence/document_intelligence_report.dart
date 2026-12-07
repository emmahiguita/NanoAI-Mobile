import '../../data/media/document_data_analyzer.dart';
import 'document_linguistic_profiler.dart';
import 'logic_reasoning_engine.dart';
import 'scanner/document_scanner_contracts.dart';

/// QUÉ HACE: Modela el reporte integral resultante del análisis de un documento
///   (OCR/texto, clasificación, extracción estructurada, lingüística, lógica y matemática).
/// CÓMO FUNCIONA: Agrupa resultados inmutables de cada submotor y expone
///   `toStructuredOutput()` para visualización o exportación a reportes/PDF.
/// POR QUÉ EXISTE: Separa el modelo de salida del motor de ejecución (SRP),
///   manteniendo ambos archivos breves y fáciles de evolucionar.
final class DocumentIntelligenceReport {
  final String sourceName;
  final String rawText;
  final bool ocrUsed;
  final DocumentDataAnalysis dataAnalysis;
  final DocumentLinguisticProfile linguisticProfile;
  final LogicEvaluationResult logicAnalysis;
  final List<String> mathAuditFindings;
  final String executiveSummary;
  final StructuredDocumentData structuredData;

  const DocumentIntelligenceReport({
    required this.sourceName,
    required this.rawText,
    required this.ocrUsed,
    required this.dataAnalysis,
    required this.linguisticProfile,
    required this.logicAnalysis,
    required this.mathAuditFindings,
    required this.executiveSummary,
    this.structuredData = const StructuredDocumentData(
      classification: DocumentClassification(
        kind: DocumentKind.generic,
        confidence: 0,
        matchedSignals: [],
      ),
    ),
  });

  DocumentIntelligenceReport copyWith({StructuredDocumentData? structuredData}) =>
      DocumentIntelligenceReport(
        sourceName: sourceName,
        rawText: rawText,
        ocrUsed: ocrUsed,
        dataAnalysis: dataAnalysis,
        linguisticProfile: linguisticProfile,
        logicAnalysis: logicAnalysis,
        mathAuditFindings: mathAuditFindings,
        executiveSummary: executiveSummary,
        structuredData: structuredData ?? this.structuredData,
      );

  /// Genera una vista textual estructurada para el usuario o el compositor PDF.
  String toStructuredOutput() {
    final kind = structuredData.classification.kind.label;
    final conf = (structuredData.classification.confidence * 100).round();
    final buf = StringBuffer()
      ..writeln('=== INTELIGENCIA DOCUMENTAL: $sourceName ===')
      ..writeln('Tipo detectado: $kind ($conf% confianza)')
      ..writeln('Fuente: ${ocrUsed ? "Cámara/PDF con OCR local" : "Texto/Datos"} (${rawText.length} caracteres).')
      ..writeln()
      ..writeln('1. RESUMEN EJECUTIVO')
      ..writeln(executiveSummary)
      ..writeln()
      ..writeln('2. ANÁLISIS LINGÜÍSTICO')
      ..writeln(linguisticProfile.toSummaryBlock())
      ..writeln()
      ..writeln('3. ANÁLISIS DE DATOS Y ESTRUCTURA')
      ..writeln(dataAnalysis.toPromptSummary(documentName: sourceName))
      ..writeln()
      ..writeln('4. ANÁLISIS LÓGICO Y NORMATIVO')
      ..writeln(logicAnalysis.summary);
    for (final rule in logicAnalysis.rulesDetected.take(8)) {
      buf.writeln('  - $rule');
    }
    for (final c in logicAnalysis.contradictions) {
      buf.writeln('  [ALERTA] $c');
    }
    if (mathAuditFindings.isNotEmpty) {
      buf.writeln('\n5. AUDITORÍA MATEMÁTICA');
      for (final f in mathAuditFindings) {
        buf.writeln('  - $f');
      }
    }
    return buf.toString().trim();
  }
}
