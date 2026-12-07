// automation_dev_screen.dart — Consola de Modo Desarrollador y Diagnóstico.
//
// QUÉ HACE:
// Permite activar el Modo Desarrollador en builds release y acceder a la tarjeta
// de permisos/puentes ([CapabilityStatusCard]), motor de automatización, grafo de
// ejecución, Edge AI, Skills, Escritura verificada y C14.
//
// CÓMO FUNCIONA:
// Observa `developerMode` en [settingsProvider] para desbloquear las secciones
// técnicas de diagnóstico tanto en debug como en APK release.
//
// POR QUÉ:
// Mantiene las opciones de desarrollo dentro de su consola dedicada sin saturar
// el menú principal de Herramientas (< 200 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_transitions.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve;
import 'package:nanoai/features/edge/edge_dev_section.dart';

import '../agent_console_section.dart';
import '../automation_visual_theme.dart';
import '../execution_graph_section.dart';
import '../skill_dev_section.dart';
import '../widgets/c14_debug_benchmark_section.dart';
import '../widgets/capability_status_card.dart';
import '../widgets/engine_status_card.dart';
import '../widgets/nano_qa_report_sheet.dart';
import 'text_keyword_lab_screen.dart';

class AutomationDevScreen extends ConsumerWidget {
  const AutomationDevScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final developerMode = ref.watch(
      settingsProvider.select((s) => s.developerMode),
    );
    final devUnlocked = developerMode || kDebugMode;

    return Theme(
      data: AutomationVisual.theme(context),
      child: Builder(
        builder: (context) {
          final visual = AutomationVisual.of(context);
          return Scaffold(
            backgroundColor: visual.canvas,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              title: const Text('Consola de desarrollo'),
            ),
            body: Stack(
              children: [
                const Positioned.fill(child: AutomationBackdrop()),
                ListView(
                  padding: const EdgeInsets.fromLTRB(
                    NanoSpacing.md,
                    NanoSpacing.md,
                    NanoSpacing.md,
                    kNanoBarScrollReserve,
                  ),
                  children: [
                    _DeveloperModeToggleCard(
                      developerMode: developerMode,
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setDeveloperMode(v),
                    ),
                    const SizedBox(height: NanoSpacing.md),
                    const CapabilityStatusCard(),
                    const SizedBox(height: NanoSpacing.md),
                    const EngineStatusCard(),
                    const SizedBox(height: NanoSpacing.md),
                    if (devUnlocked) ...[
                      const ExecutionGraphSection(),
                      const SizedBox(height: NanoSpacing.md),
                      const AgentConsoleSection(),
                      const SizedBox(height: NanoSpacing.md),
                      const EdgeDevSection(),
                      const SizedBox(height: NanoSpacing.md),
                      const SkillDevSection(),
                      const SizedBox(height: NanoSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          nanoGlassPageRoute<void>(
                            builder: (_) => const TextKeywordLabScreen(),
                          ),
                        ),
                        icon: const Icon(CupertinoIcons.keyboard, size: 16),
                        label: const Text('Escritura verificada'),
                      ),
                      const SizedBox(height: NanoSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: () => NanoQaReportSheet.show(context),
                        icon: const Icon(CupertinoIcons.checkmark_shield, size: 16),
                        label: const Text('Estudio QA y Flujos'),
                      ),
                      const SizedBox(height: NanoSpacing.md),
                      const C14DebugBenchmarkSection(),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeveloperModeToggleCard extends StatelessWidget {
  const _DeveloperModeToggleCard({
    required this.developerMode,
    required this.onChanged,
  });

  final bool developerMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return AutomationSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(
          'Activar Modo Desarrollador',
          style: TextStyle(
            color: visual.text,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          developerMode
              ? 'Diagnóstico, grafo de ejecución, Edge AI y C14 habilitados.'
              : 'Habilita las herramientas de diagnóstico avanzadas.',
          style: TextStyle(color: visual.textMuted, fontSize: 12),
        ),
        value: developerMode,
        onChanged: onChanged,
      ),
    );
  }
}
