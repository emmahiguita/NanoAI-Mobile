// payment_methods_cash_qr.part.dart — Tarjetas independientes de Efectivo y Código QR.
//
// QUÉ HACE:
// Renderiza las tarjetas de `Efectivo / Contra entrega`, `Código QR` y el interruptor
// opcional de comprobante dentro del formulario guiado de métodos de pago.
//
// CÓMO FUNCIONA:
// Cada método tiene su propio interruptor independiente para que cada negocio elija
// exactamente qué acepta sin acoplamientos rígidos.
//
// POR QUÉ EXISTE:
// Mantiene `payment_methods_guided_view.dart` por debajo de 200 líneas (SRP).
part of 'payment_methods_guided_view.dart';

List<Widget> _buildCashQrAndVerifySection({
  required AutomationVisualPalette visual,
  required PaymentMethodsData data,
  required VoidCallback onChanged,
}) => [
  PaymentMethodCard(
    visual: visual,
    title: 'Efectivo / Contra entrega',
    icon: Icons.payments_outlined,
    enabled: data.hasCod,
    onToggle: (v) {
      data.hasCod = v;
      onChanged();
    },
    fields: [
      PaymentMethodField(
        visual,
        'Condiciones de pago en efectivo',
        data.codNotes,
        (v) => data.codNotes = v,
        hint: 'Ej. Efectivo al recibir o en tienda',
      ),
    ],
  ),
  const SizedBox(height: 10),
  PaymentMethodCard(
    visual: visual,
    title: 'Código QR',
    icon: Icons.qr_code_2_rounded,
    enabled: data.hasQr,
    onToggle: (v) {
      data.hasQr = v;
      onChanged();
    },
    fields: [
      PaymentMethodField(
        visual,
        'Instrucción QR',
        data.qrNotes,
        (v) => data.qrNotes = v,
        hint: 'Ej. Solicita el código QR por este chat',
      ),
    ],
  ),
  const SizedBox(height: 10),
  SwitchListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    value: data.requireHumanVerify,
    thumbColor: paymentSwitchThumbColor(visual),
    trackColor: paymentSwitchTrackColor(visual),
    title: Text(
      'Pedir comprobante al cliente',
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: visual.text,
      ),
    ),
    subtitle: Text(
      'Instruye enviar comprobante de pago para validar la compra.',
      style: TextStyle(fontSize: 10.5, color: visual.textMuted),
    ),
    onChanged: (v) {
      data.requireHumanVerify = v;
      onChanged();
    },
  ),
];
