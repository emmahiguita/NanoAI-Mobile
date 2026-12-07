import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';
import 'bot_secret_password_tool.dart';
import 'bot_security_access.dart';

/// Mantiene los comandos de contraseñas fuera del modelo y del ledger.
abstract final class BotLocalCredentials {
  static const _audit = 'security.password_audit';
  static const _generate = 'security.secret_generator';

  /// Reconoce también los resultados denegados para excluir la entrada del historial.
  static bool isSensitive(BotExecutionResult result) =>
      result.eventId.startsWith('credential_') ||
      result.executedTools.any((id) => id == _audit || id == _generate);

  /// Solo una orden explícita del dueño puede evaluar o generar una clave local.
  static BotExecutionResult? execute(
    BotDefinition bot,
    String text, {
    required bool ownerInitiated,
  }) {
    final raw = text.trim();
    final lower = raw.toLowerCase();
    final audit = lower.startsWith('clave:');
    if (!audit && lower != 'genclave' && !lower.startsWith('genclave:')) {
      return null;
    }
    final tool = audit ? _audit : _generate;
    final allowed =
        ownerInitiated &&
        bot.enabled &&
        BotSecurityAccess.isEnabled(bot) &&
        bot.permissions.canExecute(tool);
    final output = !allowed
        ? 'Esta operación requiere una orden local con la habilidad y el permiso activos.'
        : audit
        ? BotSecretPasswordTool.auditPasswordStrength(raw.substring(6).trim())
        : BotSecretPasswordTool.generateStrongSecrets();
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'credential_${DateTime.now().microsecondsSinceEpoch}',
      isSuccess: allowed && (!audit || raw.substring(6).trim().isNotEmpty),
      responseMessage: output,
      executedTools: allowed ? [tool] : const [],
    );
  }
}
