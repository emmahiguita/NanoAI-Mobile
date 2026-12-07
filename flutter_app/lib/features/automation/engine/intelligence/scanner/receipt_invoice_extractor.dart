import 'document_scanner_contracts.dart';

export 'receipt_arithmetic_validator.dart';

/// QUÉ HACE: Extrae información estructurada de recibos, tickets y facturas
///   (comercio, ID fiscal, fecha, número, moneda, ítems, impuestos y totales).
/// CÓMO FUNCIONA: Normaliza líneas OCR, detecta metadatos por patrones fiscales
///   latinoamericanos/internacionales, parsea montos (formato US y LATAM/EU) y
///   deja explícitamente en null cualquier campo ausente sin inventar valores.
/// POR QUÉ EXISTE: Aplica Single Responsibility (SRP) para interpretación financiera
///   y alimenta tanto al editor interactivo como al divisor de gastos.
final class ReceiptInvoiceExtractor implements StructuredDocumentExtractor {
  const ReceiptInvoiceExtractor();

  @override
  Set<DocumentKind> get supportedKinds => const {
    DocumentKind.receipt,
    DocumentKind.invoice,
  };

  static final _taxIdRe = RegExp(
    r'\b(?:NIT|RUC|RFC|CIF|NIF|CUIT|TIN)\s*[:.#-]?\s*([A-Z0-9.-]{6,20})',
    caseSensitive: false,
  );
  static final _dateRe = RegExp(
    r'\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4}|\d{4}[/-]\d{1,2}[/-]\d{1,2})\b',
  );
  static final _docNumRe = RegExp(
    r'\b(?:factura|recibo|ticket|boleta|invoice|comprobante|no\.?|n[°º#])\s*[:.#-]?\s*([A-Z0-9-]{3,20})',
    caseSensitive: false,
  );
  static final _summarySkipRe = RegExp(
    r'\b(subtotal|sub\s*total|total|iva|igv|impuesto|tax|vat|descuento|discount|propina|tip|efectivo|cambio|vuelto|tarjeta|cash|change|pago|saldo)\b',
    caseSensitive: false,
  );
  static final _moneyTokenRe = RegExp(r'(?:[$€£]|COP|USD|MXN|EUR)?\s*-?\d[\d.,]*\d|\d+');

  @override
  StructuredDocumentData extract(
    String rawText,
    DocumentClassification classification,
  ) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final merchant = _extractMerchant(lines);
    final taxId = _taxIdRe.firstMatch(rawText)?.group(1)?.trim();
    final date = _dateRe.firstMatch(rawText)?.group(1)?.trim();
    final docNum = _docNumRe.firstMatch(rawText)?.group(1)?.trim();
    final currency = _detectCurrency(rawText);

    double? subtotal;
    double? discount;
    double? tax;
    double? total;
    final items = <ReceiptLineItem>[];

    for (final line in lines) {
      final lower = line.toLowerCase();
      final amount = _lastMoneyValue(line);

      if (amount != null && _summarySkipRe.hasMatch(lower)) {
        if (lower.contains('subtotal') || lower.contains('sub total')) {
          subtotal ??= amount;
        } else if (lower.contains('descuento') || lower.contains('discount')) {
          discount = (discount ?? 0) + amount.abs();
        } else if (RegExp(r'\b(iva|igv|tax|vat|impuesto)\b').hasMatch(lower)) {
          tax = (tax ?? 0) + amount;
        } else if (RegExp(r'\b(total|total\s+a\s+pagar|grand\s+total)\b').hasMatch(lower) &&
            !lower.contains('subtotal')) {
          total = amount;
        }
        continue;
      }

      final parsedItem = _parseLineItem(line, index: items.length + 1);
      if (parsedItem != null) items.add(parsedItem);
    }

    return StructuredDocumentData(
      classification: classification,
      merchant: merchant,
      taxId: taxId,
      date: date,
      documentNumber: docNum,
      currency: currency,
      items: items,
      subtotal: subtotal,
      discount: discount,
      tax: tax,
      total: total,
    );
  }

  /// Selecciona la primera línea alfabética del encabezado como comercio probable.
  String? _extractMerchant(List<String> lines) {
    for (final line in lines.take(5)) {
      if (line.length < 3 || line.length > 52) continue;
      if (_dateRe.hasMatch(line) || _taxIdRe.hasMatch(line)) continue;
      if (RegExp(r'^[0-9\s\-/:.#]+$').hasMatch(line)) continue;
      return line;
    }
    return null;
  }

  String? _detectCurrency(String text) {
    final upper = text.toUpperCase();
    if (upper.contains('COP') || upper.contains('NIT')) return 'COP';
    if (upper.contains('MXN') || upper.contains('RFC')) return 'MXN';
    if (upper.contains('EUR') || text.contains('€')) return 'EUR';
    if (upper.contains('USD')) return 'USD';
    if (text.contains(r'$')) return 'USD/COP';
    return null;
  }

  /// Extrae un ítem de línea con cantidad opcional (ej. "2x Café 12.000" o "Pan 4500").
  ReceiptLineItem? _parseLineItem(String line, {required int index}) {
    if (_summarySkipRe.hasMatch(line) || _dateRe.hasMatch(line)) return null;
    final match = RegExp(
      r'^(?:(\d+(?:[.,]\d+)?)\s*[xX*]?\s+)?([A-Za-zÁÉÍÓÚÑáéíóúñ][\wÁÉÍÓÚÑáéíóúñ\s./-]{1,42}?)\s+([$€£]?\s?\d[\d.,]*)$',
    ).firstMatch(line);
    if (match == null) return null;

    final qty = parseMoney(match.group(1) ?? '1') ?? 1.0;
    final name = (match.group(2) ?? '').trim();
    final price = parseMoney(match.group(3) ?? '');
    if (name.length < 2 || price == null || price <= 0 || qty <= 0) return null;

    return ReceiptLineItem(
      id: 'item_$index',
      name: name,
      quantity: qty,
      unitPrice: double.parse((price / qty).toStringAsFixed(2)),
      totalPrice: price,
      sourceLine: line,
    );
  }

  double? _lastMoneyValue(String line) {
    final matches = _moneyTokenRe.allMatches(line).toList();
    if (matches.isEmpty) return null;
    return parseMoney(matches.last.group(0) ?? '');
  }

  /// Parsea montos monetarios en formato LATAM/EU (12.500,50) y US (12,500.50).
  static double? parseMoney(String raw) {
    var s = raw.replaceAll(RegExp(r'[^0-9.,-]'), '');
    if (s.isEmpty || s == '-') return null;
    final lastDot = s.lastIndexOf('.');
    final lastComma = s.lastIndexOf(',');
    if (lastDot != -1 && lastComma != -1) {
      s = lastComma > lastDot
          ? s.replaceAll('.', '').replaceAll(',', '.')
          : s.replaceAll(',', '');
    } else if (lastComma != -1) {
      final decimals = s.length - lastComma - 1;
      s = decimals == 2 ? s.replaceAll(',', '.') : s.replaceAll(',', '');
    } else if (lastDot != -1) {
      final decimals = s.length - lastDot - 1;
      if (decimals == 3 && s.indexOf('.') == lastDot) s = s.replaceAll('.', '');
    }
    return double.tryParse(s);
  }
}
