import 'document_scanner_contracts.dart';

/// QUÉ HACE: Valida la consistencia aritmética de recibos y facturas extraídas.
/// CÓMO FUNCIONA: Compara suma de ítems vs subtotal/total y verifica la fórmula
///   `subtotal + impuesto - descuento == total` dentro de una tolerancia dada.
/// POR QUÉ EXISTE: Aplica SRP separando la validación financiera de la extracción
///   para detectar errores de OCR antes de dividir gastos o exportar.
final class ReceiptArithmeticValidator implements DocumentValidator {
  const ReceiptArithmeticValidator({this.tolerance = 0.05});
  final double tolerance;

  @override
  List<ValidationIssue> validate(StructuredDocumentData data) {
    final issues = <ValidationIssue>[];
    if (!data.isFinancial) return issues;

    if (data.total == null) {
      issues.add(const ValidationIssue(
        code: 'MISSING_TOTAL',
        message: 'No se detectó un campo Total explícito en el documento.',
      ));
    }
    if (data.items.isEmpty) {
      issues.add(const ValidationIssue(
        code: 'NO_ITEMS_PARSED',
        message: 'No se identificaron ítems individuales; revisa o agrega manualmente.',
      ));
      return issues;
    }

    final sum = data.itemsSum;
    final refSub = data.subtotal ?? data.total;
    if (refSub != null && (sum - refSub).abs() > tolerance) {
      issues.add(ValidationIssue(
        code: 'ITEMS_SUM_MISMATCH',
        isError: true,
        message:
            'Suma de ítems (${sum.toStringAsFixed(2)}) difiere de '
            '${data.subtotal != null ? "subtotal" : "total"} (${refSub.toStringAsFixed(2)}).',
      ));
    }

    if (data.subtotal != null && data.total != null) {
      final expected = data.subtotal! + (data.tax ?? 0) - (data.discount ?? 0);
      if ((expected - data.total!).abs() > tolerance) {
        issues.add(ValidationIssue(
          code: 'TOTAL_FORMULA_MISMATCH',
          isError: true,
          message:
              'Subtotal + impuestos - descuento (${expected.toStringAsFixed(2)}) '
              'no coincide con el total (${data.total!.toStringAsFixed(2)}).',
        ));
      }
    }
    return issues;
  }
}
