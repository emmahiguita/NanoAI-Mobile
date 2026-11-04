import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../payments/nano_payment_destinations.dart';

/// Panel de cobro compartido por aportes y negocio, sin simular una pasarela.
class NanoPaymentMethods extends StatefulWidget {
  const NanoPaymentMethods({super.key});

  /// El estado local solo evita abrir PayPal dos veces.
  @override
  State<NanoPaymentMethods> createState() => _NanoPaymentMethodsState();
}

class _NanoPaymentMethodsState extends State<NanoPaymentMethods> {
  bool _opening = false;

  /// Copia la llave confirmada; la transferencia se realiza en la entidad del pagador.
  Future<void> _copyKey() async {
    try {
      await Clipboard.setData(
        const ClipboardData(text: NanoPaymentDestinations.breBKey),
      );
      if (mounted) _message('Llave Bre-B copiada.');
    } catch (_) {
      if (mounted) _message('No se pudo copiar la llave.');
    }
  }

  /// Abre solo el destino publico validado, sin almacenar credenciales PayPal.
  Future<void> _openPaypal() async {
    final uri = NanoPaymentDestinations.paypalPaymentUri;
    if (_opening || uri == null) return;
    setState(() => _opening = true);
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          mounted) {
        _message('No se pudo abrir PayPal.');
      }
    } catch (_) {
      if (mounted) _message('No se pudo abrir PayPal.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Muestra el original sin regenerar ni alterar los datos del QR bancario.
  void _showQr() {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: const Text('QR Bre-B original'),
            leading: CloseButton(onPressed: () => Navigator.pop(context)),
          ),
          body: SafeArea(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: Image.asset(
                  NanoPaymentDestinations.breBQrAsset,
                  fit: BoxFit.contain,
                  semanticLabel: 'QR Bre-B Nu del propietario',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Informa acciones locales; nunca muestra un pago como recibido.
  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  /// Controles flexibles con textos completos y destinos compartidos.
  @override
  Widget build(BuildContext context) {
    final paypal = NanoPaymentDestinations.paypalPaymentUri;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Bre-B · Nu', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        const SelectableText('Llave celular: 3115238899'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _copyKey,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copiar llave'),
            ),
            OutlinedButton.icon(
              onPressed: _showQr,
              icon: const Icon(Icons.qr_code, size: 18),
              label: const Text('Ver QR original'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: paypal == null || _opening ? null : _openPaypal,
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(_opening ? 'Abriendo PayPal...' : 'Pagar con PayPal'),
        ),
        if (paypal == null)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('PayPal pendiente: falta el enlace publico de cobro.'),
          ),
        const SizedBox(height: 12),
        Text(
          'Antes de confirmar, revisa el destinatario en tu banco o PayPal. '
          'Nano no verifica automaticamente la recepcion del dinero.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
