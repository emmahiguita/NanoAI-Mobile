// agent_console_section.dart — Consola interactiva del motor de percepción y acciones UI.
//
// QUÉ HACE:
// Permite inspeccionar el árbol de accesibilidad Android (`snapshot`), evaluar selectores
// mini-DSL (`NanoSelector.parse`), ejecutar toques seguros al centro del nodo (`tap`),
// escribir texto con verificación de foco (`setText`) y disparar gestos globales.
//
// CÓMO FUNCIONA:
// Consume `agentExecutorProvider` y `nanoRuntimeApiProvider` mediante Riverpod,
// libera `TextEditingController` en `dispose()` para evitar fugas de memoria y adapta
// coordenadas de swipe a la orientación actual (vertical u horizontal).
//
// POR QUÉ EXISTE:
// Separa la lógica de estado/control de la vista responsiva (`agent_console_section_view.part.dart`)
// y los átomos UI (`agent_console_widgets.part.dart`) cumpliendo SRP y < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/services/nano_runtime_api_provider.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';
import 'package:nanoai/core/widgets/nano_section.dart';
import 'package:nanoai/features/automation/engine/agent_dependencies.dart';
import 'package:nanoai/features/automation/engine/execution/agent_executor.dart';
import 'package:nanoai/features/automation/engine/perception/nano_selector.dart'
    show NanoSelector, SelectorFormatException;

part 'agent_console_section_view.part.dart';
part 'agent_console_widgets.part.dart';

/// Widget raíz de la consola de depuración del agente UI.
class AgentConsoleSection extends ConsumerStatefulWidget {
  const AgentConsoleSection({super.key});

  @override
  ConsumerState<AgentConsoleSection> createState() =>
      _AgentConsoleSectionState();
}

/// Estado que coordina el ciclo de vida de controladores y llamadas a [AgentExecutor].
class _AgentConsoleSectionState extends ConsumerState<AgentConsoleSection> {
  late final AgentExecutor _executor;
  final _selectorController = TextEditingController();
  final _setTextController = TextEditingController();

  String _status = 'Sin consultar';
  List<String> _nodes = const [];
  List<String> _candidates = const [];
  String _feedback = '';
  bool _busy = false;

  /// Inicializa la referencia al ejecutor del agente al montar el estado.
  @override
  void initState() {
    super.initState();
    _executor = ref.read(agentExecutorProvider);
  }

  /// Libera determinísticamente los controladores de texto para prevenir memory leaks.
  @override
  void dispose() {
    _selectorController.dispose();
    _setTextController.dispose();
    super.dispose();
  }

  /// Valida y convierte la expresión mini-DSL escrita por el usuario en un [NanoSelector].
  NanoSelector? _parseSelector() {
    final expr = _selectorController.text.trim();
    if (expr.isEmpty) {
      setState(() => _feedback = 'Escribe un selector (ej. text=Bluetooth).');
      return null;
    }
    try {
      return NanoSelector.parse(expr);
    } on SelectorFormatException catch (e) {
      setState(() => _feedback = 'Selector inválido: ${e.message}');
      return null;
    }
  }

  /// Captura un snapshot del árbol de accesibilidad activo y resume hasta 8 nodos visibles.
  Future<void> _probe() async {
    setState(() => (_busy = true, _status = 'Consultando…'));
    try {
      final snap = await _executor.snapshot();
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (snap == null) {
          _status = 'No conectado — activar en Ajustes → Accesibilidad → NanoAI Local';
          _nodes = const [];
        } else if (snap.isEmpty) {
          _status = 'Conectado — sin ventana activa (rebind ColorOS)';
          _nodes = const [];
        } else {
          _status = 'Conectado — ${snap.package} · ${snap.nodes.length} nodos';
          _nodes = snap.visibleNodes
              .take(8)
              .map((n) => 'd${n.depth} ${n.label} @(${n.bounds.left},${n.bounds.top})')
              .toList();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => (_busy = false, _status = 'Error al consultar árbol: $e', _nodes = const []));
    }
  }

  /// Evalúa el selector contra la pantalla actual y muestra los candidatos ponderados.
  Future<void> _resolve() async {
    final selector = _parseSelector();
    if (selector == null) return;
    setState(() => (_busy = true, _feedback = 'Resolviendo…'));
    try {
      final outcome = await _executor.resolve(selector);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _feedback = outcome.reason;
        _candidates = outcome.candidates
            .map((e) => '"${e.node.label}" — ${e.score} pts [${e.matchedCriteria.join(', ')}]')
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => (_busy = false, _feedback = 'Error al resolver: $e', _candidates = const []));
    }
  }

  /// Ejecuta un toque seguro sobre el centro geométrico del nodo resuelto.
  Future<void> _tapSafe() async {
    final selector = _parseSelector();
    if (selector == null) return;
    setState(() => (_busy = true, _feedback = 'Tap seguro…'));
    try {
      final r = await _executor.tap(selector);
      if (!mounted) return;
      final label = r.targetNode?.label ?? 'nodo';
      final cx = r.targetNode?.bounds.centerX ?? 0;
      final cy = r.targetNode?.bounds.centerY ?? 0;
      final code = r.errorCode?.name ?? 'UNKNOWN';
      setState(() {
        _busy = false;
        _feedback = r.ok ? 'ok: tap en "$label" @($cx,$cy)' : 'FAIL [$code]: ${r.reason}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => (_busy = false, _feedback = 'Error al ejecutar tap: $e'));
    }
  }

  /// Introduce texto en el nodo objetivo tras verificar que recibió el foco.
  Future<void> _setText() async {
    final selector = _parseSelector();
    if (selector == null) return;
    final text = _setTextController.text.trim();
    if (text.isEmpty) {
      setState(() => _feedback = 'Escribe el texto a introducir.');
      return;
    }
    setState(() => (_busy = true, _feedback = 'Escribiendo…'));
    try {
      final r = await _executor.setText(selector, text);
      if (!mounted) return;
      final label = r.targetNode?.label ?? 'nodo';
      final code = r.errorCode?.name ?? 'UNKNOWN';
      setState(() {
        _busy = false;
        _feedback = r.ok ? 'ok: "$text" en "$label"' : 'FAIL [$code]: ${r.reason}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => (_busy = false, _feedback = 'Error al escribir texto: $e'));
    }
  }

  @override
  Widget build(BuildContext context) => _buildConsoleView(context);
}
