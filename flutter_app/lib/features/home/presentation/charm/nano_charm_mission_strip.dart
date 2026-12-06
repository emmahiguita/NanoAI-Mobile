// nano_charm_mission_strip.dart — Panel de misiones rápidas y Skills evolucionadas del Modo Charm.
// QUÉ HACE: Permite lanzar misiones reales de 1 toque a través de [NanoLifecycleEngine], muestra
//           las Skills destiladas en SQLite (versión, éxito, latencia, toggle) y el historial reciente.
// CÓMO FUNCIONA: Widget ligero sin timers ni animaciones continuas (0% CPU en reposo).
// POR QUÉ EXISTE: Separa las listas interactivas de [NanoCharmScreen] por SRP (< 150 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../skills/evolution/nano_distilled_skill.dart';
import '../../../skills/lifecycle/nano_lifecycle_state.dart';

/// Tira de misiones rápidas, Skills evolucionadas e historial reciente en Modo Nano Charm.
class NanoCharmMissionStrip extends StatelessWidget {
  const NanoCharmMissionStrip({
    super.key,
    required this.busy,
    required this.rainWatchEnabled,
    required this.rainWatchMinutes,
    required this.skills,
    required this.missions,
    required this.onRunWeather,
    required this.onRunHealth,
    required this.onOpenVoice,
    required this.onToggleRainWatch,
    required this.onToggleSkill,
  });

  final bool busy;
  final bool rainWatchEnabled;
  final int rainWatchMinutes;
  final List<NanoDistilledSkill> skills;
  final List<NanoMissionRecord> missions;
  final VoidCallback onRunWeather;
  final VoidCallback onRunHealth;
  final VoidCallback onOpenVoice;
  final ValueChanged<bool> onToggleRainWatch;
  final void Function(NanoDistilledSkill skill, bool enabled) onToggleSkill;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _actionChip(cs, CupertinoIcons.mic_fill, 'Voz 1-toque', cs.primary, busy ? null : onOpenVoice),
            _actionChip(cs, CupertinoIcons.cloud_rain, 'Clima en vivo', const Color(0xFF0284C7), busy ? null : onRunWeather),
            _actionChip(cs, CupertinoIcons.shield_lefthalf_fill, 'Chequeo Nano', const Color(0xFF10B981), busy ? null : onRunHealth),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          title: Text(
            'Vigilancia lluvia acotada (cada $rainWatchMinutes min)',
            style: TextStyle(color: cs.onSurface, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            rainWatchEnabled ? 'Activa · vuelve a reposo tras cada lectura' : 'Apagada · 0% CPU y 0 tráfico en espera',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
          ),
          value: rainWatchEnabled,
          onChanged: onToggleRainWatch,
        ),
        const SizedBox(height: 14),
        Text(
          'Skills evolucionadas (${skills.length})',
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 6),
        if (skills.isEmpty)
          Text(
            'Aún sin Skills destiladas. Ejecuta una misión para que Nano aprenda y acelere la siguiente.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          )
        else
          ...skills.take(6).map((s) => _skillTile(context, s)),
        if (missions.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Últimas misiones verificadas',
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...missions.take(5).map((m) => _missionTile(context, m)),
        ],
      ],
    );
  }

  Widget _actionChip(ColorScheme cs, IconData icon, String label, Color accent, VoidCallback? onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: cs.surfaceContainerLow,
          foregroundColor: cs.onSurface,
          side: BorderSide(color: accent.withValues(alpha: 0.45)),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        icon: Icon(icon, size: 15, color: accent),
        label: Text(label, style: TextStyle(color: cs.onSurface, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  Widget _skillTile(BuildContext context, NanoDistilledSkill s) {
    final cs = Theme.of(context).colorScheme;
    final pct = (s.successRate * 100).round();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            s.enabled ? CupertinoIcons.bolt_fill : CupertinoIcons.pause_circle,
            size: 16,
            color: s.enabled ? const Color(0xFF10B981) : cs.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.name} · v${s.version}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: cs.onSurface, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${s.channel} · $pct% éxito (${s.successCount} ok) · ${s.avgLatencyMs} ms',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: s.enabled,
            onChanged: (v) => onToggleSkill(s, v),
          ),
        ],
      ),
    );
  }

  Widget _missionTile(BuildContext context, NanoMissionRecord m) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            m.success ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.xmark_circle,
            size: 15,
            color: m.success ? const Color(0xFF10B981) : cs.error,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              '${m.goal} — ${m.summary} (${m.latencyMs} ms)',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}
