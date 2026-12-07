import '../../domain/bot/bot_definition.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_security_access.dart';

/// Relaciona el nombre de cada acción con el comando explícito del dueño.
enum BotCaptureAction {
  start('start', 'Iniciar la captura del tráfico de este dispositivo'),
  stop('stop', 'Detener la captura y analizar el archivo en el dispositivo'),
  status('status', 'Consultar el estado de PCAPdroid'),
  open('open', 'Abrir PCAPdroid');

  const BotCaptureAction(this.command, this.description);
  final String command;
  final String description;
  static final _package = RegExp(
    r'^(?:android|[A-Za-z]\w*(?:\.[A-Za-z]\w*)+)$',
  );

  /// Identifica únicamente las cuatro operaciones del controlador instalado.
  static BotCaptureAction? forTool(String tool) => values
      .where((a) => tool == 'security.pcapdroid_${a.command}')
      .firstOrNull;

  /// Identifica las propuestas de captura que pueden repetirse tras la confirmación.
  static bool isPending(Object? payload) =>
      payload is Map &&
      payload['tool'] is String &&
      forTool(payload['tool'] as String) != null;

  /// Reconoce los dos prefijos explícitos de captura local.
  static bool isCommand(String text) {
    final prefix = text.split(':').first.trim().toLowerCase();
    return text.contains(':') && (prefix == 'captura' || prefix == 'pcapdroid');
  }

  /// Interpreta la misma sintaxis que el controlador, conservando el filtro de app.
  static BotCaptureAction? forArgument(String argument) {
    final value = argument.trim().toLowerCase();
    if (value.startsWith('start ')) {
      return _package.hasMatch(argument.trim().substring(6).trim())
          ? start
          : null;
    }
    if (value == 'estado') return status;
    if (value == 'abrir') return open;
    return values.where((a) => a.command == value).firstOrNull;
  }

  /// Verifica el permiso actual tanto al proponer como al ejecutar la operación.
  bool allowed(BotDefinition bot) =>
      bot.enabled &&
      BotSecurityAccess.isEnabled(bot) &&
      bot.permissions.canExecute('security.pcapdroid_$command');

  /// Traduce una propuesta tipada a un comando fijo. Rechaza filtros desconocidos
  /// para evitar iniciar una captura más amplia de la que se pidió.
  String? argumentFor(ToolCall call) {
    if (forTool(call.tool) != this ||
        call.text != null ||
        call.selector != null ||
        call.key != null ||
        call.expect != null) {
      return null;
    }
    final args = call.args;
    if (args == null || args.isEmpty) return command;
    if (this != start || args.length != 1) return null;
    final filter = args['appFilter'];
    if (filter is! String || !_package.hasMatch(filter)) {
      return null;
    }
    return 'start $filter';
  }

  /// Devuelve la operación concreta para que Studio muestre su alcance al dueño.
  ToolOutcome propose(ToolCall call) {
    final argument = argumentFor(call);
    if (argument == null) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'Argumentos de PCAPdroid no válidos.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    final detail = this != start
        ? ''
        : argument == 'start'
        ? ' (todas las aplicaciones)'
        : ' (solo ${argument.substring(6)})';
    return ToolOutcome(
      verdict: PolicyVerdict.needsConfirmation,
      feedback: '$description$detail.',
      pendingCall: call,
    );
  }
}
