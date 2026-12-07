import 'document_scanner_contracts.dart';
import 'document_type_classifier.dart';
import 'receipt_invoice_extractor.dart';

/// QUÉ HACE: Extractor estructurado genérico para contratos, formularios,
///   certificados, identificaciones, estados de cuenta y tablas.
/// CÓMO FUNCIONA: Extrae pares clave-valor (`Campo: Valor`), fechas visibles y
///   entidades básicas sin inventar campos ausentes.
/// POR QUÉ EXISTE: Garantiza cobertura real para cualquier tipo de documento
///   que no sea recibo o factura, cumpliendo el principio Open/Closed (OCP).
final class GenericDocumentExtractor implements StructuredDocumentExtractor {
  const GenericDocumentExtractor();

  @override
  Set<DocumentKind> get supportedKinds => const {
    DocumentKind.form,
    DocumentKind.contract,
    DocumentKind.identity,
    DocumentKind.certificate,
    DocumentKind.bankStatement,
    DocumentKind.bookPage,
    DocumentKind.table,
    DocumentKind.generic,
  };

  static final _kvRe = RegExp(r'^([A-Za-zÁÉÍÓÚÑáéíóúñ0-9\s./-]{2,32})\s*:\s*(.{1,120})$');
  static final _dateRe = RegExp(
    r'\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4}|\d{4}[/-]\d{1,2}[/-]\d{1,2})\b',
  );

  @override
  StructuredDocumentData extract(
    String rawText,
    DocumentClassification classification,
  ) {
    final keyValues = <String, String>{};
    final lines = rawText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = _kvRe.firstMatch(line);
      if (match != null) {
        final key = match.group(1)!.trim();
        final val = match.group(2)!.trim();
        if (keyValues.length < 40 && val.isNotEmpty) keyValues[key] = val;
        continue;
      }
      if (line.endsWith(':') && line.length >= 3 && line.length <= 34 && i + 1 < lines.length) {
        final key = line.substring(0, line.length - 1).trim();
        final next = lines[i + 1];
        if (!next.endsWith(':') && keyValues.length < 40) {
          keyValues[key] = next;
          i++;
        }
      }
    }

    final date = _dateRe.firstMatch(rawText)?.group(1);
    final issues = <ValidationIssue>[];
    if (rawText.trim().length < 15) {
      issues.add(const ValidationIssue(
        code: 'LOW_TEXT_CONTENT',
        message: 'Texto extraído muy breve; verifica enfoque o iluminación.',
      ));
    }

    return StructuredDocumentData(
      classification: classification,
      date: date,
      keyValues: keyValues,
      issues: issues,
    );
  }
}

/// QUÉ HACE: Orquestador / Registro extensible de clasificación, extracción y validación.
/// CÓMO FUNCIONA: Clasifica el texto, selecciona el extractor compatible con el
///   `DocumentKind` detectado y aplica el validador correspondiente.
/// POR QUÉ EXISTE: Aplica OCP y DIP; permite inyectar nuevos extractores (ej.
///   identidad o nómina) sin modificar `DocumentIntelligenceEngine`.
final class DocumentExtractorRegistry {
  DocumentExtractorRegistry({
    DocumentClassifier? classifier,
    List<StructuredDocumentExtractor>? extractors,
    List<DocumentValidator>? validators,
  }) : _classifier = classifier ?? const RuleBasedDocumentClassifier(),
       _extractors = extractors ??
           const [
             ReceiptInvoiceExtractor(),
             GenericDocumentExtractor(),
           ],
       _validators = validators ?? const [ReceiptArithmeticValidator()];

  final DocumentClassifier _classifier;
  final List<StructuredDocumentExtractor> _extractors;
  final List<DocumentValidator> _validators;

  /// Ejecuta el pipeline completo: clasificar → extraer → validar.
  StructuredDocumentData process(String rawText) {
    final classification = _classifier.classify(rawText);
    final extractor = _extractors.firstWhere(
      (e) => e.supportedKinds.contains(classification.kind),
      orElse: () => const GenericDocumentExtractor(),
    );
    final extracted = extractor.extract(rawText, classification);
    return revalidate(extracted);
  }

  /// Re-ejecuta las reglas de validación tras ediciones manuales del usuario.
  StructuredDocumentData revalidate(StructuredDocumentData data) {
    final issues = <ValidationIssue>[];
    for (final v in _validators) {
      issues.addAll(v.validate(data));
    }
    return data.copyWith(issues: issues);
  }
}
