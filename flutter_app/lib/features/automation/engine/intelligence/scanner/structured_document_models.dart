/// QUÉ HACE: Modelos inmutables de dominio para documentos clasificados, ítems
///   de recibos/facturas y hallazgos de validación aritmética.
/// CÓMO FUNCIONA: Cada entidad soporta `copyWith` y `toJson` sin lógica de UI ni
///   dependencias de infraestructura, manteniendo null en campos no observados.
/// POR QUÉ EXISTE: Aplica Single Responsibility (SRP) separando los datos del
///   dominio de las interfaces/contratos de servicios.
enum DocumentKind {
  receipt('Recibo / Ticket'),
  invoice('Factura'),
  form('Formulario'),
  contract('Contrato / Legal'),
  identity('Documento de Identidad'),
  certificate('Certificado / Constancia'),
  bankStatement('Estado de Cuenta'),
  bookPage('Página / Artículo'),
  table('Tabla / Hoja de Datos'),
  generic('Documento General');

  const DocumentKind(this.label);
  final String label;
}

/// Resultado de clasificación automática con confianza y señales observadas.
final class DocumentClassification {
  const DocumentClassification({
    required this.kind,
    required this.confidence,
    required this.matchedSignals,
  });

  final DocumentKind kind;
  final double confidence;
  final List<String> matchedSignals;
}

/// Ítem individual extraído de un recibo o factura con trazabilidad a su línea OCR.
final class ReceiptLineItem {
  const ReceiptLineItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.sourceLine,
  });

  final String id;
  final String name;
  final double quantity;
  final double unitPrice;
  final double totalPrice;
  final String? sourceLine;

  ReceiptLineItem copyWith({
    String? name,
    double? quantity,
    double? unitPrice,
    double? totalPrice,
  }) => ReceiptLineItem(
    id: id,
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    unitPrice: unitPrice ?? this.unitPrice,
    totalPrice: totalPrice ?? this.totalPrice,
    sourceLine: sourceLine,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'quantity': quantity,
    'unit_price': unitPrice,
    'total_price': totalPrice,
    if (sourceLine != null) 'source_line': sourceLine,
  };
}

/// Hallazgo de validación aritmética o de integridad (nunca inventa datos faltantes).
final class ValidationIssue {
  const ValidationIssue({
    required this.code,
    required this.message,
    this.isError = false,
  });

  final String code;
  final String message;
  final bool isError;

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': isError ? 'error' : 'warning',
    'message': message,
  };
}

/// Datos estructurados extraídos de cualquier documento; campos ausentes quedan en null.
final class StructuredDocumentData {
  const StructuredDocumentData({
    required this.classification,
    this.merchant,
    this.taxId,
    this.date,
    this.documentNumber,
    this.currency,
    this.items = const [],
    this.subtotal,
    this.discount,
    this.tax,
    this.total,
    this.keyValues = const {},
    this.issues = const [],
  });

  final DocumentClassification classification;
  final String? merchant;
  final String? taxId;
  final String? date;
  final String? documentNumber;
  final String? currency;
  final List<ReceiptLineItem> items;
  final double? subtotal;
  final double? discount;
  final double? tax;
  final double? total;
  final Map<String, String> keyValues;
  final List<ValidationIssue> issues;

  bool get isFinancial =>
      classification.kind == DocumentKind.receipt ||
      classification.kind == DocumentKind.invoice;

  double get itemsSum => items.fold<double>(0, (acc, i) => acc + i.totalPrice);

  StructuredDocumentData copyWith({
    String? merchant,
    String? taxId,
    String? date,
    String? documentNumber,
    String? currency,
    List<ReceiptLineItem>? items,
    double? subtotal,
    double? discount,
    double? tax,
    double? total,
    Map<String, String>? keyValues,
    List<ValidationIssue>? issues,
  }) => StructuredDocumentData(
    classification: classification,
    merchant: merchant ?? this.merchant,
    taxId: taxId ?? this.taxId,
    date: date ?? this.date,
    documentNumber: documentNumber ?? this.documentNumber,
    currency: currency ?? this.currency,
    items: items ?? this.items,
    subtotal: subtotal ?? this.subtotal,
    discount: discount ?? this.discount,
    tax: tax ?? this.tax,
    total: total ?? this.total,
    keyValues: keyValues ?? this.keyValues,
    issues: issues ?? this.issues,
  );

  Map<String, Object?> toJson() => {
    'document_type': classification.kind.name,
    'document_label': classification.kind.label,
    'confidence': double.parse(classification.confidence.toStringAsFixed(2)),
    'matched_signals': classification.matchedSignals,
    'merchant': merchant,
    'tax_id': taxId,
    'date': date,
    'document_number': documentNumber,
    'currency': currency,
    'items': items.map((e) => e.toJson()).toList(),
    'subtotal': subtotal,
    'discount': discount,
    'tax': tax,
    'total': total,
    'key_values': keyValues,
    'validation_issues': issues.map((e) => e.toJson()).toList(),
  };
}
