// nano_lifecycle_state.dart — Estados puros, presupuesto de hardware y registros del ciclo Nano.
// QUÉ HACE: Define la máquina de estados `NanoLifecyclePhase`, el presupuesto adaptativo
//           `NanoResourceBudget` y los modelos inmutables de misiones y memoria episódica.
// CÓMO FUNCIONA: Deriva límites de reintento, timeout y animación desde `NanoDevicePerformanceTier`
//                para operar igual en equipos 32-bit/1 GB RAM que en 64-bit de gama alta.
// POR QUÉ EXISTE: Separa los modelos puros del almacenamiento y del motor por SRP (< 140 líneas).
library;

import 'package:nanoai/core/performance/nano_device_performance_tier.dart';

/// Fases deterministas del ciclo de vida puro de Nano (siempre retorna a [hibernate]).
enum NanoLifecyclePhase {
  hibernate('En reposo', '0% CPU · esperando invocación'),
  summon('Invocado', 'Despertando contexto mínimo'),
  perceive('Percibiendo', 'Leyendo sensores, clima o memoria'),
  plan('Planificando', 'Evaluando Skills locales y presupuesto'),
  act('Ejecutando', 'Aplicando canal directo o Skill'),
  verify('Verificando', 'Comprobando resultado real'),
  reflect('Reflexionando', 'Analizando fallo para corregir'),
  distill('Evolucionando', 'Destilando aprendizaje en Skill local');

  const NanoLifecyclePhase(this.label, this.detail);
  final String label;
  final String detail;
}

/// Presupuesto de recursos calculado según la RAM real del teléfono.
class NanoResourceBudget {
  const NanoResourceBudget({
    required this.maxRetries,
    required this.missionTimeout,
    required this.allowLocalLlm,
    required this.allowHeavyAnimations,
    required this.tierLabel,
  });

  final int maxRetries;
  final Duration missionTimeout;
  final bool allowLocalLlm;
  final bool allowHeavyAnimations;
  final String tierLabel;

  /// Construye un presupuesto seguro desde [NanoDevicePerformanceTier].
  factory NanoResourceBudget.fromDevice() {
    final tier = NanoDevicePerformanceTier.instance;
    if (tier.isExtremeLowRam) {
      return const NanoResourceBudget(
        maxRetries: 1,
        missionTimeout: Duration(seconds: 15),
        allowLocalLlm: false,
        allowHeavyAnimations: false,
        tierLabel: 'Ultra Eco (≤ 2 GB RAM)',
      );
    }
    if (tier.isLowRam) {
      return const NanoResourceBudget(
        maxRetries: 1,
        missionTimeout: Duration(seconds: 20),
        allowLocalLlm: false,
        allowHeavyAnimations: false,
        tierLabel: 'Eco Adaptativo (≤ 4 GB RAM)',
      );
    }
    return const NanoResourceBudget(
      maxRetries: 2,
      missionTimeout: Duration(seconds: 30),
      allowLocalLlm: true,
      allowHeavyAnimations: true,
      tierLabel: 'Híbrido Completo (64-bit)',
    );
  }
}

/// Registro verificable de una misión ejecutada por el motor de ciclo de vida.
class NanoMissionRecord {
  const NanoMissionRecord({
    required this.id,
    required this.goal,
    required this.channel,
    required this.success,
    required this.latencyMs,
    required this.summary,
    required this.createdAt,
    this.usedSkillId,
  });

  final String id;
  final String goal;
  final String channel;
  final bool success;
  final int latencyMs;
  final String summary;
  final DateTime createdAt;
  final String? usedSkillId;

  Map<String, Object?> toMap() => {
    'id': id,
    'goal': goal,
    'channel': channel,
    'success': success ? 1 : 0,
    'latency_ms': latencyMs,
    'used_skill_id': usedSkillId,
    'summary': summary,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory NanoMissionRecord.fromMap(Map<String, Object?> m) => NanoMissionRecord(
    id: m['id'] as String,
    goal: m['goal'] as String,
    channel: m['channel'] as String,
    success: (m['success'] as int? ?? 0) == 1,
    latencyMs: m['latency_ms'] as int? ?? 0,
    usedSkillId: m['used_skill_id'] as String?,
    summary: m['summary'] as String? ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int? ?? 0),
  );
}

/// Entrada de memoria episódica local (correcciones, contexto y aprendizajes).
class NanoEpisodeRecord {
  const NanoEpisodeRecord({
    required this.id,
    required this.topic,
    required this.lesson,
    required this.outcome,
    required this.createdAt,
  });

  final String id;
  final String topic;
  final String lesson;
  final String outcome;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'topic': topic,
    'lesson': lesson,
    'outcome': outcome,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory NanoEpisodeRecord.fromMap(Map<String, Object?> m) => NanoEpisodeRecord(
    id: m['id'] as String,
    topic: m['topic'] as String,
    lesson: m['lesson'] as String,
    outcome: m['outcome'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int? ?? 0),
  );
}
