import 'package:flutter/material.dart';
import 'nano_personal_tab_padding.dart';
import '../widgets/whatsapp_reply_delay_card.dart';
import 'nano_personal_quiet_hours_card.dart';

/// Cada control aquí guarda una preferencia consumida por el pipeline de envío.
class NanoPersonalTimingTab extends StatelessWidget {
  const NanoPersonalTimingTab({super.key});
  @override
  /// Usa el margen de contenido; NanoShellBarScope reserva la navegacion.
  Widget build(BuildContext context) => ListView(
    padding: nanoPersonalTabPadding(context),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: const [
      WhatsAppReplyDelayCard(),
      SizedBox(height: 12),
      NanoPersonalQuietHoursCard(),
    ],
  );
}
