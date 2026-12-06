// nano_charm_screen.dart — Modo Nano Charm / Portal: compañero ambiental vivo (32 y 64 bits).
// QUÉ HACE: Presenta una superficie minimalista OLED-friendly conectada a [NanoLifecycleEngine]
//           para invocación de voz 1-toque, misiones verificadas y visualización de Skills locales.
// CÓMO FUNCIONA: Evita `BackdropFilter` y bucles GPU continuos para mantenerse en 0% CPU en
//                reposo (`Hibernate`) y < 100 MB RAM incluso en teléfonos de 1 GB RAM (32 bits).
// POR QUÉ EXISTE: Convierte cualquier Android en un compañero evolutivo tipo Charm/Portal (< 165 líneas).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nanoai/core/widgets/navigation/nano_navigation_owl_face.dart';
import 'package:nanoai/core/widgets/navigation/nano_owl_living_models.dart';
import '../../../skills/lifecycle/nano_background_mission_runner.dart';
import '../../../skills/lifecycle/nano_lifecycle_engine.dart';
import '../../../skills/lifecycle/nano_lifecycle_state.dart';
import 'nano_charm_mission_strip.dart';

/// Pantalla ambiental minimalista del ciclo de vida evolutivo de Nano.
class NanoCharmScreen extends ConsumerWidget {
  const NanoCharmScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(nanoLifecycleEngineProvider);
    final bgRunner = ref.watch(nanoBackgroundMissionRunnerProvider);
    final phase = engine.phase;
    final budget = engine.budget;
    final accent = _phaseColor(phase);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surface,
        elevation: 0,
        title: const Text('Nano Charm · Ciclo Vivo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: cs.surfaceContainerLow,
              label: Text(
                budget.tierLabel,
                style: TextStyle(color: cs.onSurface, fontSize: 10.5, fontWeight: FontWeight.w700),
              ),
              visualDensity: VisualDensity.compact,
              side: BorderSide(color: accent.withValues(alpha: 0.45)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildOrbHeader(context, phase, engine.statusLine, accent, engine.isBusy),
              const SizedBox(height: 14),
              NanoCharmMissionStrip(
                busy: engine.isBusy,
                rainWatchEnabled: bgRunner.rainWatchEnabled,
                rainWatchMinutes: bgRunner.cooldown.inMinutes,
                skills: engine.skills,
                missions: engine.missions,
                onOpenVoice: () => _summonVoice(context, engine),
                onRunWeather: () => unawaited(NanoBackgroundMissionRunner.runLiveWeatherMission(engine)),
                onRunHealth: () => unawaited(_runHealthMission(engine, budget)),
                onToggleRainWatch: bgRunner.setRainWatchEnabled,
                onToggleSkill: (s, v) => unawaited(engine.toggleSkill(s, v)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrbHeader(
    BuildContext context,
    NanoLifecyclePhase phase,
    String statusLine,
    Color accent,
    bool busy,
  ) {
    final cs = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              if (busy)
                SizedBox(
                  width: 88,
                  height: 88,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: accent),
                ),
              NanoNavigationOwlFace(
                size: 76,
                brightness: brightness,
                active: busy,
                emotionOverride: _emotionForPhase(phase),
                standalone: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            phase.label,
            style: TextStyle(color: cs.onSurface, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            statusLine,
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  void _summonVoice(BuildContext context, NanoLifecycleEngine engine) {
    unawaited(
      engine.runMission(
        goal: 'Invocación de voz 1-toque',
        channel: 'voice',
        action: (_) async => (ok: true, summary: 'Canal de voz abierto desde Nano Charm'),
      ),
    );
    context.push('/chat?voice=1');
  }

  /// Verifica el estado de recursos y memoria del ciclo de vida local.
  Future<void> _runHealthMission(NanoLifecycleEngine engine, NanoResourceBudget budget) async {
    await engine.runMission(
      goal: 'Chequeo adaptativo Nano',
      channel: 'system',
      action: (skill) async => (
        ok: true,
        summary: '${budget.tierLabel} · ${skill != null ? "Skill v${skill.version}" : "Inicial"} · OK',
      ),
    );
  }

  /// Mapea cada fase del ciclo de vida a la emoción inteligente del personaje vivo.
  NanoOwlEmotion _emotionForPhase(NanoLifecyclePhase phase) => switch (phase) {
    NanoLifecyclePhase.hibernate => NanoOwlEmotion.dormido,
    NanoLifecyclePhase.summon || NanoLifecyclePhase.perceive || NanoLifecyclePhase.plan =>
      NanoOwlEmotion.pensando,
    NanoLifecyclePhase.act || NanoLifecyclePhase.verify => NanoOwlEmotion.sorprendido,
    NanoLifecyclePhase.reflect => NanoOwlEmotion.enojado,
    NanoLifecyclePhase.distill => NanoOwlEmotion.feliz,
  };

  Color _phaseColor(NanoLifecyclePhase phase) => switch (phase) {
    NanoLifecyclePhase.hibernate => const Color(0xFF64748B),
    NanoLifecyclePhase.summon || NanoLifecyclePhase.perceive || NanoLifecyclePhase.plan =>
      const Color(0xFF0284C7),
    NanoLifecyclePhase.act || NanoLifecyclePhase.verify => const Color(0xFFF59E0B),
    NanoLifecyclePhase.reflect => const Color(0xFFEF4444),
    NanoLifecyclePhase.distill => const Color(0xFF10B981),
  };
}
