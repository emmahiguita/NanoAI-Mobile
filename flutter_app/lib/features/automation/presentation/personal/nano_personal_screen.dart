/// NANO-PERSONAL-SCREEN — Pantalla unificada y estudio completo de Nano Personal.
library;

import 'package:flutter/material.dart';
import '../widgets/nano_agent_tabs.dart';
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

  @override
  /// Conserva reglas y pestanas del perfil con reserva y presentacion compartidas.
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.sizeOf(context).height < 500;

    return DefaultTabController(
      length: 6,
      initialIndex: initialTabIndex.clamp(0, 5),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        body: NanoShellBarScope(
          slotId: 'nano_personal',
          child: SafeArea(
            top: true,
            bottom: false,
            child: Column(
              children: [
                const AutomationBackHeader(),
                NanoPersonalHeader(
                  compact: compact,
                  isActive: ref
                      .watch(ruleRegistryProvider)
                      .isWhatsAppRuleActive(MessagingPackage.whatsapp),
                  activeChannels:
                      ref
                          .watch(ruleRegistryProvider)
                          .isWhatsAppRuleActive(MessagingPackage.whatsapp)
                      ? const ['WhatsApp · regla habilitada']
                      : const [],
                ),
                const NanoAgentTabs(
                  labels: [
                    'Frases y Diálogos',
                    'Tiempos y Envío',
                    'Memorias',
                    'Identidad',
                    'Supervisión',
                    'Contactos',
                  ],
                ),
                const SizedBox(height: 8),
                const Expanded(
                  child: TabBarView(
                    children: [
                      NanoPersonalPhrasesTab(),
                      NanoPersonalTimingTab(),
                      NanoPersonalMemoryTab(),
                      NanoPersonalIdentityTab(),
                      NanoPersonalChannelsTab(),
                      NanoPersonalContactsTab(),

                      // Mismo almacén que Inicio y Centro de Mensajes; no se copia.
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
