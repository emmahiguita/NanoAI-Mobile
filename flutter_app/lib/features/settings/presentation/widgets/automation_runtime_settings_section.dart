import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../automation/presentation/automation_visual_theme.dart';
import '../../../automation/presentation/widgets/automation_settings_pickers.dart';
import '../../../automation/presentation/widgets/settings_tile_components.dart';
import '../../../automation/presentation/widgets/whatsapp_integration_cards.dart';

/// Sección de ajustes operativos de automatización y ejecución en segundo plano.
///
/// 1. Qué hace: Expone el selector de modo de ejecución del agente y aloja la tarjeta
///    de automatización en segundo plano ([BackgroundAutomationCard]).
/// 2. Para qué sirve: Evita duplicar el selector de "Modelo para responder" que ya
///    se gestiona como paso 1 dentro de [BackgroundAutomationCard].
/// 3. Cómo funciona: Observa [settingsProvider] y delega la apertura del selector modal
///    a [AutomationSettingsPickers.pickMode].
/// 4. Entradas y salidas: Lee `agentAutomationMode` desde Riverpod y dispara su picker.
/// 5. Dependencias: [settingsProvider], [SettingsCard], [SettingsRow], [BackgroundAutomationCard].
/// 6. Estado modificado: Delega el cambio de modo al notifier de [settingsProvider].
/// 7. Errores controlados: Sin estados huérfanos ni controles duplicados en la misma columna.
/// 8. Responsabilidad arquitectónica: Capa Presentation (sección de ajustes de automatización).
class AutomationRuntimeSettingsSection extends ConsumerWidget {
  const AutomationRuntimeSettingsSection({super.key});

  /// Construye la tarjeta de modo de ejecución y la sección de segundo plano sin redundancias.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Automatización'),
        SettingsCard(
          children: [
            SettingsRow(
              icon: Icons.shield_outlined,
              title: 'Modo de ejecución',
              subtitle: settings.agentAutomationMode.description,
              trailing: ValueBadge(label: settings.agentAutomationMode.label),
              onTap: () => AutomationSettingsPickers.pickMode(context, ref),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const AutomationSectionLabel('Ejecución en segundo plano'),
        const BackgroundAutomationCard(),
      ],
    );
  }
}
