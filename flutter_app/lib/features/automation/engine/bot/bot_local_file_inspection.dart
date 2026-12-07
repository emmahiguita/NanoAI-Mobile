import 'dart:io';
import '../../domain/bot/bot_definition.dart';
import 'bot_apk_forensics_tool.dart';
import 'bot_crypto_inventory_tool.dart';
import 'bot_execution_result.dart';
import 'bot_secret_password_tool.dart';
import 'bot_security_access.dart';
import 'bot_security_react_tools.dart';
import 'bot_wifi_audit_tool.dart';

/// Separa las rutas de archivos seleccionados de los destinos de red.
abstract final class BotLocalFileInspection {
  static const _tools = {
    'apk': 'security.apk_forensics',
    'forense': 'security.apk_forensics',
    'secretos': 'security.secret_scanner',
    'crypto': 'security.crypto_inventory',
    'pcap': 'security.pcap_forensics',
  };

  /// Consume el comando incluso si la ruta o el permiso fallan para evitar su
  /// reenvío al modelo. Solo los lectores locales reciben la ruta validada.
  static Future<BotExecutionResult?> execute(
    BotDefinition bot,
    String text, {
    required bool ownerInitiated,
  }) async {
    final raw = text.trim();
    final separator = raw.indexOf(':');
    if (separator < 0) return null;
    final tool = _tools[raw.substring(0, separator).toLowerCase()];
    if (tool == null) return null;
    final path = raw.substring(separator + 1).trim().replaceAll('"', '');
    final watch = Stopwatch()..start();
    final event = 'file_${DateTime.now().microsecondsSinceEpoch}';
    final allowed =
        ownerInitiated &&
        bot.enabled &&
        BotSecurityAccess.isEnabled(bot) &&
        bot.permissions.allowFileSystemRead &&
        bot.permissions.canExecute(tool);
    if (!allowed ||
        path.isEmpty ||
        path.contains('://') ||
        path.replaceAll('\\', '/').startsWith('//')) {
      return BotExecutionResult(
        botId: bot.id,
        eventId: event,
        isSuccess: false,
        responseMessage: allowed
            ? 'Selecciona un archivo o carpeta local.'
            : 'Esta lectura requiere permiso del perfil y una orden local del dueño.',
      );
    }
    try {
      final output = await switch (tool) {
        'security.apk_forensics' => BotApkForensicsTool.inspectPath(path),
        'security.secret_scanner' => BotSecretPasswordTool.scanPath(path),
        'security.crypto_inventory' => BotCryptoInventoryTool.scanPath(path),
        'security.pcap_forensics' => BotWifiAuditTool.inspectPcapFile(path),
        _ => throw StateError('Herramienta de lectura desconocida'),
      };
      return BotExecutionResult(
        botId: bot.id,
        eventId: event,
        responseMessage: output,
        executedTools: [tool],
        isSuccess: !BotSecurityReactTools.isFailureOutput(output),
        executionDurationMs: watch.elapsedMilliseconds,
        reasoningSummary:
            File(path).uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ??
            'archivo local',
      );
    } on Exception {
      return BotExecutionResult(
        botId: bot.id,
        eventId: event,
        isSuccess: false,
        executedTools: [tool],
        responseMessage: 'No se pudo leer el archivo o la carpeta local.',
        executionDurationMs: watch.elapsedMilliseconds,
      );
    }
  }
}
