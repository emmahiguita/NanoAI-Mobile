// payment_methods_guided_view.dart
//
// QUÉ HACE:
// Vista de formulario guiado con Material Expressive 3 para configurar métodos de pago.
//
// CÓMO FUNCIONA:
// - Despliega tarjetas colapsables/activables por método (Transferencia, Billetera, Link, Contra entrega, QR).
// - Provee campos con espaciado ergonómico optimizado para modo horizontal y vertical.
// - Evita llamadas a Overlay.of(context) en tooltips usando Semantics accesible.
//
// POR QUÉ:
// Mantiene el código desacoplado (SOLID - SRP) con menos de 200 líneas y navegación táctil intuitiva.

import 'package:flutter/material.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';
import 'payment_method_card.dart';
import 'payment_methods_models.dart';

part 'payment_methods_cash_qr.part.dart';

class PaymentMethodsGuidedView extends StatelessWidget {
  final PaymentMethodsData data;
  final VoidCallback onChanged;

  const PaymentMethodsGuidedView({
    super.key,
    required this.data,
    required this.onChanged,
  });

  @override
  /// Conserva los campos desplazables y diferencia indicador y pista del interruptor.
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaymentMethodCard(
            visual: visual,
            title: 'Transferencia Bancaria',
            icon: Icons.account_balance_rounded,
            enabled: data.hasTransfer,
            onToggle: (v) {
              data.hasTransfer = v;
              onChanged();
            },
            fields: [
              PaymentMethodField(
                visual,
                'Banco',
                data.bankName,
                (v) => data.bankName = v,
                hint: 'Ej. Banco principal',
              ),
              PaymentMethodField(
                visual,
                'Tipo',
                data.accountType,
                (v) => data.accountType = v,
                hint: 'Ahorros / Corriente',
              ),
              PaymentMethodField(
                visual,
                'Número de cuenta',
                data.accountNumber,
                (v) => data.accountNumber = v,
                hint: 'Ej. 123-456789-01',
              ),
              PaymentMethodField(
                visual,
                'Titular',
                data.accountHolder,
                (v) => data.accountHolder = v,
                hint: 'Nombre o Razón Social',
              ),
              PaymentMethodField(
                visual,
                'ID fiscal / Documento',
                data.accountDoc,
                (v) => data.accountDoc = v,
                hint: 'Opcional (NIT, RFC, NIF, RUT)',
              ),
            ],
          ),
          const SizedBox(height: 10),
          PaymentMethodCard(
            visual: visual,
            title: 'Billetera Digital',
            icon: Icons.phone_android_rounded,
            enabled: data.hasWallet,
            onToggle: (v) {
              data.hasWallet = v;
              onChanged();
            },
            fields: [
              PaymentMethodField(
                visual,
                'Billetera',
                data.walletName,
                (v) => data.walletName = v,
                hint: 'Ej. PayPal, Mercado Pago, Nequi, Zelle',
              ),
              PaymentMethodField(
                visual,
                'Número o identificador',
                data.walletNumber,
                (v) => data.walletNumber = v,
                hint: 'Teléfono, correo o alias',
              ),
            ],
          ),
          const SizedBox(height: 10),
          PaymentMethodCard(
            visual: visual,
            title: 'Enlace de Pago',
            icon: Icons.link_rounded,
            enabled: data.hasLink,
            onToggle: (v) {
              data.hasLink = v;
              onChanged();
            },
            fields: [
              PaymentMethodField(
                visual,
                'Pasarela',
                data.linkProvider,
                (v) => data.linkProvider = v,
                hint: 'Ej. Stripe, Mercado Pago, Wompi, PayPal',
              ),
              PaymentMethodField(
                visual,
                'Enlace URL',
                data.linkUrl,
                (v) => data.linkUrl = v,
                hint: 'https://checkout...',
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._buildCashQrAndVerifySection(
            visual: visual,
            data: data,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
