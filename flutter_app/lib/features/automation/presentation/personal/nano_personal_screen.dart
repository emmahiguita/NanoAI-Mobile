/// NANO-PERSONAL-SCREEN — Pantalla unificada y estudio completo de Nano Personal.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../widgets/nano_agent_tabs.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/widgets/navigation/nano_navigation_panel.dart';
import '../automation_visual_theme.dart';
import 'nano_personal_channels_tab.dart';
import 'nano_personal_contacts_tab.dart';
import 'nano_personal_header.dart';
import 'nano_personal_identity_tab.dart';
import 'nano_personal_memory_tab.dart';
import 'nano_personal_phrases_tab.dart';
import 'nano_personal_timing_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/messaging/messaging_package.dart';

class NanoPersonalScreen extends ConsumerWidget {
  final int initialTabIndex;

  const NanoPersonalScreen({super.key, this.initialTabIndex = 0});

  static const _compactLabels = [
    'Frases',
    'Tiempos',
    'Memorias',
    'Identidad',
    'Supervisión',
    'Contactos',
  ];
  static const _fullLabels = [
    'Frases y Diálogos',
    'Tiempos y Envío',
    'Memorias',
    'Identidad',
    'Supervisión',
    'Contactos',
  ];

  /// Adapta la cabecera al espacio que deja el teclado y conserva la pestaña.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final isActive =
        !isIos &&
        ref
            .watch(ruleRegistryProvider)
            .isWhatsAppRuleActive(MessagingPackage.whatsapp);

    return DefaultTabController(
      length: _fullLabels.length,
      initialIndex: initialTabIndex.clamp(0, _fullLabels.length - 1),
      animationDuration: NanoMotion.reduceMotion(context)
          ? Duration.zero
          : null,
      child: Scaffold(
        body: NanoShellBarScope(
          slotId: 'nano_personal',
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final extraTextHeight =
                    MediaQuery.textScalerOf(context).scale(22) - 22;
                final compact =
                    constraints.maxHeight < 460 + extraTextHeight * 3;
                return Column(
                  children: [
                    _PersonalPageHeader(
                      compact: compact,
                      isActive: isActive,
                      usesWhatsAppWeb: isIos,
                    ),
                    NanoAgentTabs(
                      labels: compact ? _compactLabels : _fullLabels,
                    ),
                    const SizedBox(height: 4),
                    const Expanded(
                      child: TabBarView(
                        children: [
                          NanoPersonalPhrasesTab(),
                          NanoPersonalTimingTab(),
                          NanoPersonalMemoryTab(),
                          NanoPersonalIdentityTab(),
                          NanoPersonalChannelsTab(),
                          NanoPersonalContactsTab(),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Reserva la fila de navegación a la marca y mantiene las pestañas desplazables.
class _PersonalPageHeader extends StatelessWidget {
  const _PersonalPageHeader({
    required this.compact,
    required this.isActive,
    required this.usesWhatsAppWeb,
  });

  final bool compact;
  final bool isActive;
  final bool usesWhatsAppWeb;

  /// Reduce la cabecera sin quitar el acceso Atrás ni comprimir las pestañas.
  @override
  Widget build(BuildContext context) {
    if (!compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AutomationBackHeader(),
          NanoPersonalHeader(
            isActive: isActive,
            usesWhatsAppWeb: usesWhatsAppWeb,
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Atrás',
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'Nano Personal',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
