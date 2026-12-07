import 'document_scanner_contracts.dart';

/// QUÉ HACE: Clasifica automáticamente el texto extraído de un documento en una
///   de las 10 categorías documentales soportadas.
/// CÓMO FUNCIONA: Evalúa señales léxicas y estructurales ponderadas en español e
///   inglés (impuestos, cláusulas, saldos, identificaciones, tablas) y calcula
///   una confianza normalizada junto con las evidencias encontradas.
/// POR QUÉ EXISTE: Permite enrutar cada documento al extractor especializado
///   correcto sin depender de internet ni de modelos externos obligatorios.
final class RuleBasedDocumentClassifier implements DocumentClassifier {
  const RuleBasedDocumentClassifier();

  static final _rules = <DocumentKind, List<_SignalRule>>{
    DocumentKind.invoice: [
      _SignalRule('factura', RegExp(r'\b(factura|invoice|fev|cufe|cfdi)\b', caseSensitive: false), 4),
      _SignalRule('id_fiscal', RegExp(r'\b(nit|ruc|rfc|cif|cuit|tin)\b', caseSensitive: false), 3),
      _SignalRule('impuesto', RegExp(r'\b(iva|igv|vat|tax|impuesto)\b', caseSensitive: false), 2),
      _SignalRule('subtotal_total', RegExp(r'\b(subtotal|total\s+a\s+pagar|grand\s+total)\b', caseSensitive: false), 2),
    ],
    DocumentKind.receipt: [
      _SignalRule('recibo_ticket', RegExp(r'\b(recibo|ticket|boleta|comprobante|receipt|pos)\b', caseSensitive: false), 4),
      _SignalRule('pago_cambio', RegExp(r'\b(efectivo|cambio|vuelto|propina|tarjeta|cash|change)\b', caseSensitive: false), 3),
      _SignalRule('total', RegExp(r'\b(total|subtotal|iva|descuento)\b', caseSensitive: false), 2),
      _SignalRule('precios', RegExp(r'[\$€]\s?\d|\d+[.,]\d{2}\b'), 2),
    ],
    DocumentKind.contract: [
      _SignalRule('contrato', RegExp(r'\b(contrato|acuerdo|convenio|agreement|contract)\b', caseSensitive: false), 4),
      _SignalRule('titulo_valor', RegExp(r'\b(pagar[eé]|promissory\s+note|t[ií]tulo\s+valor|letra\s+de\s+cambio)\b', caseSensitive: false), 5),
      _SignalRule('clausulas', RegExp(r'\b(cl[aá]usula|estipula|obligaciones|partes|vigencia)\b', caseSensitive: false), 3),
      _SignalRule('obligacion_pago', RegExp(r'\b(deudor|acreedor|beneficiario|suscriptor|incondicionalmente|vencimiento|inter[eé]s\s+moratorio)\b', caseSensitive: false), 3),
      _SignalRule('firmas', RegExp(r'\b(firma|representante\s+legal|testigo|jurisdicci[oó]n)\b', caseSensitive: false), 2),
    ],
    DocumentKind.identity: [
      _SignalRule('doc_id', RegExp(r'\b(c[eé]dula|pasaporte|dni|licencia\s+de\s+conducir|passport|identity)\b', caseSensitive: false), 5),
      _SignalRule('datos_personales', RegExp(r'\b(nacionalidad|fecha\s+de\s+nacimiento|sexo|estatura|rh)\b', caseSensitive: false), 3),
    ],
    DocumentKind.certificate: [
      _SignalRule('certificado', RegExp(r'\b(certificado|constancia|diploma|acredita|certificate)\b', caseSensitive: false), 5),
      _SignalRule('otorga', RegExp(r'\b(se\s+otorga|certifica\s+que|expedido|folio)\b', caseSensitive: false), 3),
    ],
    DocumentKind.bankStatement: [
      _SignalRule('extracto', RegExp(r'\b(estado\s+de\s+cuenta|extracto|bank\s+statement|movimientos)\b', caseSensitive: false), 5),
      _SignalRule('saldos', RegExp(r'\b(saldo\s+anterior|saldo\s+final|d[eé]bito|cr[eé]dito|iban|clabe)\b', caseSensitive: false), 3),
    ],
    DocumentKind.form: [
      _SignalRule('formulario', RegExp(r'\b(formulario|solicitud|inscripci[oó]n|form|application)\b', caseSensitive: false), 4),
      _SignalRule('campos', RegExp(r'\[\s?[xX ]?\s?\]|nombre\s*:|tel[eé]fono\s*:|correo\s*:', caseSensitive: false), 2),
    ],
    DocumentKind.table: [
      _SignalRule('delimitadores', RegExp(r'(?:[^\n]*[,;\t|][^\n]*\n){3,}'), 4),
      _SignalRule('encabezados', RegExp(r'\b(c[oó]digo|descripci[oó]n|cantidad|precio|estado)\b', caseSensitive: false), 2),
    ],
    DocumentKind.bookPage: [
      _SignalRule('capitulo', RegExp(r'\b(cap[ií]tulo|secci[oó]n|p[aá]gina|chapter|referencias)\b', caseSensitive: false), 3),
      _SignalRule('parrafos', RegExp(r'(?:[^\n]{90,}\n?){3,}'), 2),
    ],
  };

  @override
  DocumentClassification classify(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) {
      return const DocumentClassification(
        kind: DocumentKind.generic,
        confidence: 0.0,
        matchedSignals: [],
      );
    }

    var bestKind = DocumentKind.generic;
    var bestScore = 0;
    var bestSignals = <String>[];

    for (final entry in _rules.entries) {
      var score = 0;
      final signals = <String>[];
      for (final rule in entry.value) {
        if (rule.pattern.hasMatch(text)) {
          score += rule.weight;
          signals.add(rule.name);
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestKind = entry.key;
        bestSignals = signals;
      }
    }

    if (bestScore < 4) {
      return DocumentClassification(
        kind: DocumentKind.generic,
        confidence: text.length > 20 ? 0.45 : 0.25,
        matchedSignals: bestSignals,
      );
    }

    final confidence = (0.45 + (bestScore / 14.0) * 0.50).clamp(0.50, 0.96);
    return DocumentClassification(
      kind: bestKind,
      confidence: confidence,
      matchedSignals: bestSignals,
    );
  }
}

final class _SignalRule {
  const _SignalRule(this.name, this.pattern, this.weight);
  final String name;
  final RegExp pattern;
  final int weight;
}
