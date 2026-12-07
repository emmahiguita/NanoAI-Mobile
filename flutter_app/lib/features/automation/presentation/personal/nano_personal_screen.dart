/// NANO-PERSONAL-SCREEN — Pantalla unificada y estudio completo de Nano Personal.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../../core/widgets/navigation/nano_navigation_panel.dart';
import 'nano_personal_channels_tab.dart';
import 'nano_personal_contacts_tab.dart';
import 'nano_personal_glass_tabs.dart';
import 'nano_personal_header.dart';
import 'nano_personal_identity_tab.dart';
import 'nano_personal_liquid_theme.dart';
import 'nano_personal_liquid_widgets.dart';
import 'nano_personal_memory_tab.dart';
import 'nano_personal_phrases_tab.dart';
import 'nano_personal_sandbox_window.dart';
import 'nano_personal_timing_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/messaging/messaging_package.dart';

part 'nano_personal_page_header.part.dart';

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
    final registry = ref.watch(ruleRegistryProvider);
    final isActive =
        !isIos &&
        (registry.isWhatsAppRuleActive(MessagingPackage.whatsapp) ||
            registry.isWhatsAppRuleActive(MessagingPackage.whatsappBusiness));

    final liquid = NanoPersonalLiquidPalette.of(context);
    return DefaultTabController(
      length: _fullLabels.length,
      initialIndex: initialTabIndex.clamp(0, _fullLabels.length - 1),
      animationDuration: NanoMotion.reduceMotion(context)
          ? Duration.zero
          : null,
      child: Scaffold(
        backgroundColor: liquid.baseBackground,
        body: NanoShellBarScope(
          slotId: 'nano_personal',
          child: NanoLiquidBackground(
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
                      NanoPersonalGlassTabs(
                        labels: compact ? _compactLabels : _fullLabels,
                      ),
                      const SizedBox(height: 6),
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
      ),
    );
  }
}
