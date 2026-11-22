// automation_dev_screen.dart — Consola de Modo Desarrollador y Diagnóstico Integral.
//
// QUÉ HACE:
// Centraliza el interruptor maestro de Modo Desarrollador (habilitable en release),
// la tarjeta factual de permisos/puentes ([CapabilityStatusCard]), accesos directos
// al Flasheador/Sideload, Estudio Documental, Gestor de Skills, Laboratorio de
// Escritura Verificada, motor de automatización, grafo de ejecución, Edge AI y C14.
//
// CÓMO FUNCIONA:
// Observa `developerMode` en [settingsProvider] para desbloquear todas las opciones
// avanzadas de diagnóstico y benchmarking tanto en debug como en APK release.
//
// POR QUÉ:
// Permite al usuario activar el Modo Desarrollador en su dispositivo real y usar
// todas las herramientas y componentes antes huérfanos sin depender de `kDebugMode`.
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
import '../document_studio/document_studio_screen.dart';
import '../execution_graph_section.dart';
import '../skill_dev_section.dart';
import '../widgets/c14_debug_benchmark_section.dart';
import '../widgets/capability_status_card.dart';
import '../widgets/engine_status_card.dart';
import 'nano_flasher_tools_screen.dart';
import 'skill_manager_screen.dart';
import 'text_keyword_lab_screen.dart';

export '../document_studio/document_studio_screen.dart';
export 'nano_flasher_tools_screen.dart';
export 'skill_manager_screen.dart';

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
              title: const Text('Modo Desarrollador y Consola'),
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
                    _DeveloperModeMasterCard(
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

class _DeveloperModeMasterCard extends StatelessWidget {
  const _DeveloperModeMasterCard({
    required this.developerMode,
    required this.onChanged,
  });

  final bool developerMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return AutomationSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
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
                  ? 'Opciones avanzadas, Flasheador, Sideload, Laboratorio y Benchmarks activos.'
                  : 'Habilita diagnóstico profundo, Flasheador APK, consola ADB/Shizuku y C14.',
              style: TextStyle(color: visual.textMuted, fontSize: 12),
            ),
            value: developerMode,
            onChanged: onChanged,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  nanoGlassPageRoute<void>(
                    builder: (_) => const NanoFlasherToolsScreen(),
                  ),
                ),
                icon: const Icon(CupertinoIcons.bolt_horizontal_circle, size: 16),
                label: const Text('Flasheador y Sistema'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  nanoGlassPageRoute<void>(
                    builder: (_) => const DocumentStudioScreen(),
                  ),
                ),
                icon: const Icon(CupertinoIcons.doc_text_search, size: 16),
                label: const Text('Estudio Documental'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  nanoGlassPageRoute<void>(
                    builder: (_) => const SkillManagerScreen(),
                  ),
                ),
                icon: const Icon(CupertinoIcons.square_stack_3d_up, size: 16),
                label: const Text('Gestor de Skills'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  nanoGlassPageRoute<void>(
                    builder: (_) => const TextKeywordLabScreen(),
                  ),
                ),
                icon: const Icon(CupertinoIcons.keyboard, size: 16),
                label: const Text('Escritura verificada'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
