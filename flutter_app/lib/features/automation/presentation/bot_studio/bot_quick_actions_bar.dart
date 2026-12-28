// bot_quick_actions_bar.dart — Barra de acciones rápidas, SAF y exportación para BotTestDialog.
// QUÉ HACE: Renderiza los chips contextuales de [BotQuickActionsCatalog], abre el selector SAF
//   nativo (`file_picker`) para Forense APK y Secretos, y exporta reportes PDF / JSON / MD.
// CÓMO FUNCIONA: Delega la selección de acciones en [BotQuickActionsCatalog] y la generación de
//   reportes en [BotSecurityReportPdf], manteniendo el widget enfocado solo en UI (< 135L SRP).
// POR QUÉ EXISTE: Acelera auditorías seguras en 1 toque manteniendo BotTestDialog < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../domain/bot/bot_definition.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_local_credentials.dart';
import '../../engine/bot/bot_security_report_pdf.dart';
import 'bot_quick_actions_catalog.dart';
import 'bot_quick_action_input.dart';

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

    final primary = actions.take(2).toList(growable: false);
    final more = actions.length > 2 ? actions.sublist(2) : const <BotQuickAction>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final act in primary)
              FilledButton.tonalIcon(
                onPressed: running ? null : () => _handleActionTap(context, act),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                icon: Icon(act.icon, size: 15),
                label: Text(act.label, style: const TextStyle(fontSize: 11.5)),
              ),
            if (more.isNotEmpty)
              MenuAnchor(
                builder: (context, controller, _) => OutlinedButton.icon(
                  onPressed: running
                      ? null
                      : () => controller.isOpen ? controller.close() : controller.open(),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(NanoIcons.grid, size: 15),
                  label: Text('Herramientas (${more.length})', style: const TextStyle(fontSize: 11.5)),
                ),
                menuChildren: [
                  for (final act in more)
                    MenuItemButton(
                      leadingIcon: Icon(act.icon, size: 17, color: scheme.primary),
                      onPressed: running ? null : () => _handleActionTap(context, act),
                      child: Text(act.label, style: const TextStyle(fontSize: 12.5)),
                    ),
                ],
              ),
          ],
        ),
        if (lastResult?.eventId.startsWith('osv_') == true) ...[
          const SizedBox(height: 6),
          ActionChip(
            avatar: Icon(NanoIcons.copy, size: 14, color: scheme.primary),
            label: const Text('Copiar consulta OSV', style: TextStyle(fontSize: 11.5)),
            visualDensity: VisualDensity.compact,
            onPressed: () => _copyText(context, lastResult!.responseMessage, 'Consulta OSV copiada'),
          ),
        ] else if (lastResult != null && !BotLocalCredentials.isSensitive(lastResult!)) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ActionChip(
                avatar: Icon(NanoIcons.docText, size: 14, color: scheme.primary),
                label: const Text('PDF Ejecutivo', style: TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                onPressed: () => BotSecurityReportPdf.generateAndSharePdf(
                  bot: bot,
                  target: BotQuickActionsCatalog.targetHost(currentInput),
                  result: lastResult!,
                ),
              ),
              ActionChip(
                avatar: Icon(NanoIcons.code, size: 14, color: scheme.secondary),
                label: const Text('JSON', style: TextStyle(fontSize: 11)),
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
              ActionChip(
                avatar: Icon(NanoIcons.copy, size: 14, color: scheme.secondary),
                label: const Text('Markdown', style: TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                onPressed: () => _copyText(
                  context,
                  BotSecurityReportPdf.formatMarkdownReport(bot, lastResult!),
                  'Reporte Markdown con SHA-256 copiado',
                ),
              ),
            ],
          ),
        ],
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
