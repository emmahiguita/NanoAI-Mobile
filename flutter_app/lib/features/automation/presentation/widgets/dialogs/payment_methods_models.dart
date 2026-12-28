// payment_methods_models.dart
//
// QUÉ HACE:
// Modelo de datos y serialización para los métodos de pago elegidos por cada empresa.
//
// CÓMO FUNCIONA:
// - Delega el parseo de texto libre a `payment_methods_parser.part.dart`.
// - Recompone un texto consolidado limpio (sin dobles puntos ni paréntesis vacíos).
//
// POR QUÉ EXISTE:
// Mantiene los datos de cobro agnósticos a país/banco y estrictamente < 120 líneas (SRP).

part 'payment_methods_parser.part.dart';

class PaymentMethodsData {
  bool hasTransfer;
  String bankName;
  String accountType;
  String accountNumber;
  String accountHolder;
  String accountDoc;

  bool hasWallet;
  String walletName;
  String walletNumber;

  bool hasLink;
  String linkProvider;
  String linkUrl;

  bool hasCod;
  String codNotes;

  bool hasQr;
  String qrNotes;

  bool requireHumanVerify;
  String customNotes;

  PaymentMethodsData({
    this.hasTransfer = false,
    this.bankName = '',
    this.accountType = 'Ahorros',
    this.accountNumber = '',
    this.accountHolder = '',
    this.accountDoc = '',
    this.hasWallet = false,
    this.walletName = '',
    this.walletNumber = '',
    this.hasLink = false,
    this.linkProvider = '',
    this.linkUrl = '',
    this.hasCod = false,
    this.codNotes = 'Pago contra entrega en efectivo al recibir',
    this.hasQr = false,
    this.qrNotes = 'Solicita el código QR por este chat',
    this.requireHumanVerify = true,
    this.customNotes = '',
  });

  factory PaymentMethodsData.fromText(String rawText) =>
      _parsePaymentMethodsText(rawText);

  static String stripTrailingDots(String v) =>
      v.trim().replaceAll(RegExp(r'\.+$'), '').trim();

  String toConsolidatedText() {
    final parts = <String>[];
    if (hasTransfer && accountNumber.trim().isNotEmpty) {
      final bank = bankName.trim();
      final type = accountType.trim();
      final doc = accountDoc.trim().isNotEmpty ? ' (ID: ${accountDoc.trim()})' : '';
      final holder = accountHolder.trim().isNotEmpty
          ? ' a nombre de ${accountHolder.trim()}$doc'
          : '';
      final prefix = [
        'Transferencia',
        if (bank.isNotEmpty) bank,
        if (type.isNotEmpty) '($type)',
      ].join(' ');
      parts.add('$prefix: ${accountNumber.trim()}$holder');
    }
    if (hasWallet && walletNumber.trim().isNotEmpty) {
      final label = walletName.trim().isNotEmpty ? walletName.trim() : 'Billetera digital';
      parts.add('$label: ${walletNumber.trim()}');
    }
    if (hasLink && linkUrl.trim().isNotEmpty) {
      final prov = linkProvider.trim();
      final head = prov.isNotEmpty ? 'Enlace de pago ($prov)' : 'Enlace de pago';
      parts.add('$head: ${linkUrl.trim()}');
    }
    if (hasCod && codNotes.trim().isNotEmpty) {
      parts.add(stripTrailingDots(codNotes));
    }
    if (hasQr && qrNotes.trim().isNotEmpty) {
      parts.add(stripTrailingDots(qrNotes));
    }
    if (requireHumanVerify && parts.isNotEmpty) {
      parts.add(
        'Una vez realizado el pago, envía tu comprobante por este chat para confirmar el pedido',
      );
    }
    if (customNotes.trim().isNotEmpty) {
      parts.add(stripTrailingDots(customNotes));
    }
    final clean = parts.map(stripTrailingDots).where((e) => e.isNotEmpty).toList();
    return clean.isEmpty ? '' : '${clean.join('. ')}.';
  }
}
