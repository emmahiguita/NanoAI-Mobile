import 'dart:io';

import 'structured_document_models.dart';

export 'structured_document_models.dart';

/// QUÉ HACE: Define los puertos e interfaces SOLID del motor de escaneo e
///   inteligencia documental (clasificador, extractor, validador y exportador).
/// CÓMO FUNCIONA: Expone contratos `abstract interface class` desacoplados de
///   cualquier motor OCR, UI o sistema de archivos concreto.
/// POR QUÉ EXISTE: Aplica Dependency Inversion (DIP) e Interface Segregation (ISP)
///   para extender tipos documentales o exportadores sin modificar el núcleo.

/// Contrato SOLID para clasificación automática de documentos.
abstract interface class DocumentClassifier {
  DocumentClassification classify(String rawText);
}

/// Contrato SOLID para extractores especializados (Open/Closed Principle).
abstract interface class StructuredDocumentExtractor {
  Set<DocumentKind> get supportedKinds;
  StructuredDocumentData extract(
    String rawText,
    DocumentClassification classification,
  );
}

/// Contrato SOLID para validación aritmética y de integridad.
abstract interface class DocumentValidator {
  List<ValidationIssue> validate(StructuredDocumentData data);
}

/// Contrato SOLID para exportación estructurada sin mutar el archivo original.
abstract interface class DocumentExporter {
  Future<File> exportJson(StructuredDocumentData data, {required String baseName});
  Future<File> exportCsv(StructuredDocumentData data, {required String baseName});
}
