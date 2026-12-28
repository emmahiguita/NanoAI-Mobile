// payment_methods_parser.part.dart — Parser de texto libre a PaymentMethodsData.
//
// QUÉ HACE:
// Reconoce medios de pago desde texto libre o estructurado (transferencia, billeteras
// globales, enlaces de pago, efectivo/contra entrega, código QR y solicitud de comprobante).
//
// CÓMO FUNCIONA:
// Evalúa cada oración con patrones tolerantes sin imponer bancos ni plataformas específicas.
//
// POR QUÉ EXISTE:
// Mantiene `payment_methods_models.dart` por debajo de 200 líneas aplicando SRP.
part of 'payment_methods_models.dart';

const _walletKeywords = [
  'nequi',
  'daviplata',
  'paypal',
  'mercado pago',
  'zelle',
  'yape',
  'plin',
  'pix',
  'bizum',
  'billetera',
];

const _linkKeywords = ['enlace de pago', 'link', 'stripe', 'wompi', 'pse', 'bold'];

PaymentMethodsData _parsePaymentMethodsText(String rawText) {
  final data = PaymentMethodsData();
  final clean = rawText.trim();
  if (clean.isEmpty) return data;
  data.requireHumanVerify = false;

  final otherNotes = <String>[];
  for (final s in clean.split(RegExp(r'\r?\n|\.\s+'))) {
    final lower = s.toLowerCase();
    if (lower.contains('transferencia') ||
        lower.contains('banco') ||
        lower.contains('cuenta')) {
      data.hasTransfer = true;
      final mBank = RegExp(
        r'transferencia\s*([a-záéíóúñ\s]*?)(?:\s*\((.*?)\))?:\s*([0-9\-\s]+)',
        caseSensitive: false,
      ).firstMatch(s);
      if (mBank != null) {
        data.bankName = mBank.group(1)?.trim() ?? data.bankName;
        data.accountType = mBank.group(2)?.trim() ?? data.accountType;
        data.accountNumber = mBank.group(3)?.trim() ?? '';
      } else {
        otherNotes.add(s.trim());
      }
      final mHolder = RegExp(
        r'a nombre de\s+([a-záéíóúñ\s]+?)(?:\s*\(|\.|$)',
        caseSensitive: false,
      ).firstMatch(s);
      if (mHolder != null) data.accountHolder = mHolder.group(1)?.trim() ?? '';
      final mDoc = RegExp(
        r'(?:cc\/nit|cc|nit|id|rfc|rut|nif)[\s:]*([0-9A-Za-z\.\-]+)',
        caseSensitive: false,
      ).firstMatch(s);
      if (mDoc != null) data.accountDoc = mDoc.group(1)?.trim() ?? '';
    } else if (_walletKeywords.any(lower.contains)) {
      data.hasWallet = true;
      final mWall = RegExp(
        r'(nequi(?:\s*\/\s*daviplata)?|daviplata|dale|movii|paypal|mercado\s*pago|zelle|yape|plin|pix|bizum|billetera(?:\s+digital)?)[\s:]+([^\.]+)',
        caseSensitive: false,
      ).firstMatch(s);
      if (mWall != null) {
        data.walletName = mWall.group(1)?.trim() ?? data.walletName;
        data.walletNumber = mWall.group(2)?.trim() ?? '';
      } else {
        otherNotes.add(s.trim());
      }
    } else if (_linkKeywords.any(lower.contains)) {
      data.hasLink = true;
      final mLink = RegExp(
        r'enlace de pago\s*(?:\((.*?)\))?:\s*(https?:\/\/[^\s]+)',
        caseSensitive: false,
      ).firstMatch(s);
      if (mLink != null) {
        data.linkProvider = mLink.group(1)?.trim() ?? data.linkProvider;
        data.linkUrl = mLink.group(2)?.trim() ?? '';
      } else {
        otherNotes.add(s.trim());
      }
    } else if (lower.contains('contra entrega') ||
        lower.contains('contraentrega') ||
        lower.contains('efectivo')) {
      data.hasCod = true;
      data.codNotes = s.trim();
    } else if (lower.contains('código qr') ||
        lower.contains('codigo qr') ||
        lower.contains('qr')) {
      data.hasQr = true;
      data.qrNotes = s.trim();
    } else if (lower.contains('comprobante') ||
        lower.contains('soporte') ||
        lower.contains('verificación')) {
      data.requireHumanVerify = true;
    } else if (s.trim().isNotEmpty) {
      otherNotes.add(s.trim());
    }
  }
  data.customNotes = otherNotes
      .map(PaymentMethodsData.stripTrailingDots)
      .where((e) => e.isNotEmpty)
      .join('. ');
  return data;
}
