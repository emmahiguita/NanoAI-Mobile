// QUÉ HACE:
// Diálogo principal con Material Expressive 3 para configurar los métodos de pago comerciales.
//
// CÓMO FUNCIONA:
// - Integra DialogContainerShell para adaptación ergonómica a modo horizontal y vertical sin overflow.
// - Conmuta con un toque entre vista guiada estructurada (PaymentMethodsGuidedView) y edición en texto libre.
// - Utiliza Semantics en lugar de Tooltip para garantizar cero fallos de 'No Overlay'.
//
// POR QUÉ:
// Aplica SOLID (SRP/DIP), descomponiendo la lógica en submódulos especializados (< 150 líneas).

import 'package:flutter/material.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';
import 'dialog_container_shell.dart';
import 'guided_fact_dialog_header.dart';
import 'payment_methods_guided_view.dart';
import 'payment_methods_models.dart';

class PaymentMethodsDialog extends StatefulWidget {
  final String initial;

  const PaymentMethodsDialog({super.key, required this.initial});

  @override
  State<PaymentMethodsDialog> createState() => _PaymentMethodsDialogState();
}

class _PaymentMethodsDialogState extends State<PaymentMethodsDialog> {
  late final PaymentMethodsData _data;
  late final TextEditingController _rawController;
  bool _isRawMode = false;

  /// Abre instrucciones existentes literalmente, incluidas cuentas y enlaces.
  @override
  void initState() {
    super.initState();
    _data = PaymentMethodsData.fromText(widget.initial);
    _rawController = TextEditingController(text: widget.initial);
    _isRawMode = widget.initial.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _rawController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    if (!_isRawMode) {
      _rawController.text = _data.toConsolidatedText();
    } else {
      final updated = PaymentMethodsData.fromText(_rawController.text);
      _data.hasTransfer = updated.hasTransfer;
      _data.bankName = updated.bankName;
      _data.accountType = updated.accountType;
      _data.accountNumber = updated.accountNumber;
      _data.accountHolder = updated.accountHolder;
      _data.accountDoc = updated.accountDoc;
      _data.hasWallet = updated.hasWallet;
      _data.walletName = updated.walletName;
      _data.walletNumber = updated.walletNumber;
      _data.hasLink = updated.hasLink;
      _data.linkProvider = updated.linkProvider;
      _data.linkUrl = updated.linkUrl;
      _data.hasCod = updated.hasCod;
      _data.codNotes = updated.codNotes;
      _data.hasQr = updated.hasQr;
      _data.qrNotes = updated.qrNotes;
      _data.requireHumanVerify = updated.requireHumanVerify;
      _data.customNotes = updated.customNotes;
    }
    setState(() => _isRawMode = !_isRawMode);
  }

  void _onSave() {
    final result = _isRawMode
        ? _rawController.text.trim()
        : _data.toConsolidatedText().trim();
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.55)),
    );
    return DialogContainerShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GuidedFactDialogHeader(
            title: 'Métodos de pago',
            icon: Icons.account_balance_wallet_rounded,
            isRawMode: _isRawMode,
            onToggleMode: _toggleMode,
          ),
          const Divider(height: 1),
          Flexible(
            child: _isRawMode
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: TextField(
                      controller: _rawController,
                      minLines: 4,
                      maxLines: 8,
                      cursorColor: visual.accent,
                      style: TextStyle(
                        color: visual.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Describe cómo tus clientes pueden pagarte (transferencia, tarjeta, billetera digital, efectivo)...',
                        hintStyle: TextStyle(
                          color: visual.textMuted.withValues(alpha: 0.6),
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: visual.isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.all(14),
                        border: border,
                        enabledBorder: border,
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: visual.accent,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  )
                : PaymentMethodsGuidedView(
                    data: _data,
                    onChanged: () => setState(() {}),
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: visual.textMuted, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _onSave,
                  style: FilledButton.styleFrom(
                    backgroundColor: visual.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Guardar',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
