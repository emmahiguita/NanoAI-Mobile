// bot_quick_actions_bar.dart — Barra de acciones rápidas, SAF y exportación para BotTestDialog.
// QUÉ HACE: Renderiza los chips contextuales de [BotQuickActionsCatalog], abre el selector SAF
//   nativo (`file_picker`) para Forense APK y Secretos, y exporta reportes PDF / JSON / MD.
// CÓMO FUNCIONA: Delega la selección de acciones en [BotQuickActionsCatalog] y la generación de
//   reportes en [BotSecurityReportPdf], manteniendo el widget enfocado solo en UI (< 135L SRP).
// POR QUÉ EXISTE: Acelera auditorías seguras en 1 toque manteniendo BotTestDialog < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_security_access.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';
import '../../engine/bot/bot_security_report_pdf.dart';
import 'bot_quick_actions_catalog.dart';
import 'bot_quick_action_input.dart';
import 'bot_security_scope_dialog.dart';

/// Barra horizontal de chips rápidos contextuales + Scope + PDF Ejecutivo + Copiar JSON/MD.
class BotQuickActionsBar extends StatelessWidget {
  const BotQuickActionsBar({
    super.key,
    required this.bot,
    required this.running,
    required this.currentInput,
    required this.lastResult,
    required this.onSelectCommand,
  });

  final BotDefinition bot;
  final bool running;
  final String currentInput;
  final BotExecutionResult? lastResult;
  final void Function(String command, {required bool autoRun}) onSelectCommand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final actions = BotQuickActionsCatalog.forBot(bot, currentInput);
    if (actions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final act in actions)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: Icon(act.icon, size: 15, color: scheme.primary),
                    label: Text(
                      act.label,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: running
                        ? null
                        : () => _handleActionTap(context, act),
                  ),
                ),
              if (BotSecurityAccess.isEnabled(bot))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.policy_rounded,
                      size: 15,
                      color: scheme.tertiary,
                    ),
                    label: const Text(
                      'Scope',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => BotSecurityScopeDialog.show(context),
                  ),
                ),
              if (lastResult?.eventId.startsWith('osv_') == true)
                ActionChip(
                  label: const Text('Copiar consulta OSV'),
                  onPressed: () => _copyText(
                    context,
                    lastResult!.responseMessage,
                    'Consulta OSV copiada',
                  ),
                )
              else if (lastResult != null &&
                  !BotLocalCredentials.isSensitive(lastResult!)) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                    label: const Text(
                      'PDF Ejecutivo',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => BotSecurityReportPdf.generateAndSharePdf(
                      bot: bot,
                      target: BotQuickActionsCatalog.targetHost(currentInput),
                      result: lastResult!,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.data_object_rounded,
                      size: 15,
                      color: scheme.secondary,
                    ),
                    label: const Text(
                      'Copiar JSON',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copyText(
                      context,
                      BotSecurityReportPdf.buildCanonicalJson(
                        bot: bot,
                        target: BotQuickActionsCatalog.targetHost(currentInput),
                        res: lastResult!,
                      ),
                      'Reporte JSON canónico (v1.0) copiado',
                    ),
                  ),
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.copy_all_rounded,
                    size: 15,
                    color: scheme.secondary,
                  ),
                  label: const Text(
                    'Copiar MD',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _copyText(
                    context,
                    BotSecurityReportPdf.formatMarkdownReport(bot, lastResult!),
                    'Reporte Markdown con SHA-256 copiado',
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Traduce los selectores de archivos y el formulario OSV a comandos explícitos del dueño.
  Future<void> _handleActionTap(
    BuildContext context,
    BotQuickAction act,
  ) async {
    final selection = await BotQuickActionInput.resolve(context, act);
    if (selection != null && context.mounted) {
      onSelectCommand(selection.$1, autoRun: selection.$2);
    }
  }

  static Future<void> _copyText(
    BuildContext context,
    String text,
    String notice,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(notice), duration: const Duration(seconds: 2)),
      );
    }
  }
}
