import 'package:flutter/material.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../widgets/whatsapp_reply_delay_card.dart';
import 'nano_personal_quiet_hours_card.dart';

/// Cada control aquí guarda una preferencia consumida por el pipeline de envío.
class NanoPersonalTimingTab extends StatelessWidget {
  const NanoPersonalTimingTab({super.key});
  @override
  /// Usa el margen de contenido; NanoShellBarScope reserva la navegacion.
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        MediaQuery.orientationOf(context) == Orientation.landscape
            ? kNanoBarScrollReserveLandscape
            : kNanoBarScrollReserve,
      ),
    children: const [
      WhatsAppReplyDelayCard(),
      SizedBox(height: 12),
      NanoPersonalQuietHoursCard(),
    ],
  );
}
