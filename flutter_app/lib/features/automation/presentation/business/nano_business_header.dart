import 'package:flutter/material.dart';
import '../../../../core/widgets/nano_business_icon.dart';
import '../automation_visual_theme.dart';
import 'nano_business_status_badge.dart';

class NanoBusinessHeader extends StatelessWidget {
  final String businessName;
  final bool isActive;
  final List<String> activeChannels;
  final ValueChanged<bool>? onToggleActive;

  const NanoBusinessHeader({
    super.key,
    required this.businessName,
    this.isActive = true,
    this.activeChannels = const ['WhatsApp Business'],
    this.onToggleActive,
  });

  /// Da espacio al nombre completo y separa la accion de estado de la identidad.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const NanoBusinessIcon(size: 36, isTile: true),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  businessName.isEmpty ? 'Nano Negocio' : businessName,
                  style: TextStyle(
                    color: visual.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              NanoBusinessStatusBadge(
                isActive: isActive,
                onChanged: onToggleActive,
              ),
              if (activeChannels.isNotEmpty)
                Text(
                  activeChannels.join(' · '),
                  style: TextStyle(color: visual.textMuted, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
