/// Bus de telemetría MCP en vivo para observar tráfico, curaciones y latencias.
///
/// Conecta [McpToolHandler] con la UI del grafo sin acoplar el núcleo de
/// ejecución a widgets de Flutter. No almacena credenciales ni cuerpos crudos.
library;

import 'dart:async';
import 'package:flutter/foundation.dart';

/// Fases observables durante la validación y despacho de una herramienta MCP.
enum McpTelemetryPhase {
  validating,
  schemaHealed,
  dispatching,
  succeeded,
  failed,
  pinBlocked,
}

/// Evento inmutable publicado cada vez que una herramienta MCP cambia de fase.
class McpTelemetryEvent {
  const McpTelemetryEvent({
    required this.serverId,
    required this.toolName,
    required this.qualifiedName,
    required this.phase,
    required this.timestamp,
    this.latencyMs,
    this.summary = '',
    this.healedFields = const [],
  });

  final String serverId;
  final String toolName;
  final String qualifiedName;
  final McpTelemetryPhase phase;
  final DateTime timestamp;
  final int? latencyMs;
  final String summary;
  final List<String> healedFields;
}

/// Métricas agregadas para un nodo del grafo (`core`, `mcp.server.*` o `mcp.tool.*`).
class McpNodeMetrics {
  const McpNodeMetrics({
    this.inFlight = 0,
    this.totalCalls = 0,
    this.successCount = 0,
    this.errorCount = 0,
    this.healedCount = 0,
    this.emaLatencyMs = 0,
    this.lastPhase,
    this.lastEventAt,
    this.lastSummary,
  });

  final int inFlight;
  final int totalCalls;
  final int successCount;
  final int errorCount;
  final int healedCount;
  final double emaLatencyMs;
  final McpTelemetryPhase? lastPhase;
  final DateTime? lastEventAt;
  final String? lastSummary;

  McpNodeMetrics apply(McpTelemetryEvent event) {
    final nextInFlight = switch (event.phase) {
      McpTelemetryPhase.validating => inFlight + 1,
      McpTelemetryPhase.dispatching => inFlight == 0 ? 1 : inFlight,
      McpTelemetryPhase.schemaHealed => inFlight,
      McpTelemetryPhase.succeeded ||
      McpTelemetryPhase.failed ||
      McpTelemetryPhase.pinBlocked => inFlight > 0 ? inFlight - 1 : 0,
    };
    final isTerminal =
        event.phase == McpTelemetryPhase.succeeded ||
        event.phase == McpTelemetryPhase.failed ||
        event.phase == McpTelemetryPhase.pinBlocked;
    final nextTotal = isTerminal ? totalCalls + 1 : totalCalls;
    final nextSuccess =
        event.phase == McpTelemetryPhase.succeeded ? successCount + 1 : successCount;
    final nextErrors = (event.phase == McpTelemetryPhase.failed ||
            event.phase == McpTelemetryPhase.pinBlocked)
        ? errorCount + 1
        : errorCount;
    final nextHealed = event.phase == McpTelemetryPhase.schemaHealed
        ? healedCount + event.healedFields.length
        : healedCount;
    final ms = event.latencyMs;
    final nextEma = ms == null
        ? emaLatencyMs
        : (emaLatencyMs == 0 ? ms.toDouble() : emaLatencyMs * 0.7 + ms * 0.3);

    return McpNodeMetrics(
      inFlight: nextInFlight,
      totalCalls: nextTotal,
      successCount: nextSuccess,
      errorCount: nextErrors,
      healedCount: nextHealed,
      emaLatencyMs: nextEma,
      lastPhase: event.phase,
      lastEventAt: event.timestamp,
      lastSummary: event.summary.isEmpty ? lastSummary : event.summary,
    );
  }
}

/// Bus reactivo con buffer circular acotado y stream broadcast para animaciones vivas.
class McpExecutionTelemetryBus extends ChangeNotifier {
  static const int _maxEvents = 64;
  static const int _energyDecayMs = 3500;

  final List<McpTelemetryEvent> _recent = [];
  final Map<String, McpNodeMetrics> _metrics = {};
  final StreamController<McpTelemetryEvent> _controller =
      StreamController<McpTelemetryEvent>.broadcast();
  DateTime? _lastActivityAt;
  bool _disposed = false;

  Stream<McpTelemetryEvent> get events => _controller.stream;

  List<McpTelemetryEvent> get recentEvents => List.unmodifiable(_recent);

  /// Devuelve una vista inmutable de las métricas por nodo para pintar aristas sin mutaciones.
  Map<String, McpNodeMetrics> get nodeMetricsSnapshot => Map.unmodifiable(_metrics);

  McpNodeMetrics? metricsForNode(String nodeId) => _metrics[nodeId];

  bool get hasActiveTraffic => (_metrics['core']?.inFlight ?? 0) > 0;

  /// Energía normalizada (`0.0..1.0`) para modular shaders y pulso del grafo.
  double get liveEnergy {
    if (hasActiveTraffic) return 1.0;
    final last = _lastActivityAt;
    if (last == null) return 0.0;
    final elapsedMs = DateTime.now().difference(last).inMilliseconds;
    if (elapsedMs >= _energyDecayMs) return 0.0;
    return (1.0 - (elapsedMs / _energyDecayMs)).clamp(0.0, 1.0);
  }

  /// Registra un evento y actualiza simultáneamente `core`, servidor y herramienta.
  void record(McpTelemetryEvent event) {
    if (_disposed) return;
    _lastActivityAt = event.timestamp;
    _recent.add(event);
    if (_recent.length > _maxEvents) {
      _recent.removeAt(0);
    }

    for (final key in [
      'core',
      'mcp.server.${event.serverId}',
      'mcp.tool.${event.qualifiedName}',
    ]) {
      final current = _metrics[key] ?? const McpNodeMetrics();
      _metrics[key] = current.apply(event);
    }

    if (!_controller.isClosed) {
      _controller.add(event);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_controller.close());
    super.dispose();
  }
}
