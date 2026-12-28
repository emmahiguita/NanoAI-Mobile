// bot_studio_screen.dart — Pantalla principal de Bot Studio dentro del shell de Nano.
// QUÉ HACE: Lista, filtra, crea, edita y elimina bots especializados conectados al runtime real.
// CÓMO FUNCIONA: Observa `botsListProvider`, delega cabecera/filtros a `bot_studio_header_widgets.dart`
//   y reserva `nanoDockBottomReserve(context)` en el `ListView` para no ocultar el último bot.
// POR QUÉ EXISTE: Centraliza la gestión de agentes cumpliendo SRP y límite estricto < 199 líneas.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_dock_geometry.dart'
    show nanoDockBottomReserve;
import '../../../../core/widgets/navigation/nano_navigation_panel.dart';
import '../../application/bot/bot_execution_history_store.dart';
import '../../application/bot/bot_skills_catalog.dart';
import '../../application/bot/bot_studio_providers.dart';
import '../../application/bot/telegram_bot_providers.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_permissions.dart';
import '../../domain/bot/bot_role.dart';
import '../automation_layout.dart';
import '../automation_visual_theme.dart';
import 'bot_card.dart';
import 'bot_editor_dialog.dart';
import 'bot_studio_header_widgets.dart';
import 'bot_test_dialog.dart';
import 'telegram_bot_config_dialog.dart';

/// Pantalla principal de Bot Studio con reserva geométrica de dock y sin FAB duplicado.
///
/// 1. Qué hace: Muestra y administra los agentes definidos en `botsListProvider`.
/// 2. Para qué sirve: Permite crear, filtrar, activar/desactivar y editar bots desde un solo flujo.
/// 3. Cómo funciona: Renderiza un `ListView` con `nanoDockBottomReserve(context)` para que ninguna
///    tarjeta quede bajo la cápsula Liquid Glass inferior.
/// 4. Entradas y salidas: Lee `botsListProvider` y persiste cambios vía `botsListProvider.notifier`.
/// 5. Dependencias: Riverpod, [BotCard], [BotEditorDialog], [BotStudioHeader], [NanoShellBarScope].
/// 6. Estado modificado: Filtro local `_filterRole` y lista persistida de bots.
/// 7. Errores controlados: Maneja estados `loading`, `error`, lista vacía y `mounted` tras await.
/// 8. Responsabilidad arquitectónica: Presentation/Automation (orquestador de Bot Studio).
class BotStudioScreen extends ConsumerStatefulWidget {
  const BotStudioScreen({super.key});

  @override
  ConsumerState<BotStudioScreen> createState() => _BotStudioScreenState();
}

class _BotStudioScreenState extends ConsumerState<BotStudioScreen> {
  BotRole? _filterRole;

  @override
  void initState() { super.initState(); BotExecutionHistoryStore.ensureLoaded(); }

  /// Crea una plantilla inicial de bot con skills y permisos sincronizados para el editor.
  Future<void> _onCreateBot() async {
    final now = DateTime.now();
    final defaultSkills = BotSkillsCatalog.defaultSkillsForRole(BotRole.assistant);
    final template = BotDefinition(
      id: 'bot_${now.millisecondsSinceEpoch}',
      name: 'Nuevo Asistente',
      role: BotRole.assistant,
      goal: BotRole.assistant.defaultGoal,
      channels: const ['whatsapp', 'app_ui'],
      skillIds: defaultSkills,
      permissions: BotPermissions.forSkills(skillIds: defaultSkills),
      createdAt: now,
      updatedAt: now,
    );
    final created = await BotEditorDialog.show(context, template);
    if (!mounted || created == null) return;
    ref.read(botsListProvider.notifier).saveBot(created);
  }

  /// Abre el editor para modificar un bot existente y persiste los cambios confirmados.
  Future<void> _onEditBot(BotDefinition bot) async {
    final updated = await BotEditorDialog.show(context, bot);
    if (!mounted || updated == null) return;
    ref.read(botsListProvider.notifier).saveBot(updated);
  }

  @override
  Widget build(BuildContext context) {
    final botsAsync = ref.watch(botsListProvider);
    final tgState = ref.watch(telegramBotRuntimeProvider);

    return Theme(
      data: AutomationVisual.theme(context),
      child: Builder(
        builder: (context) {
          final visual = AutomationVisual.of(context);
          return Scaffold(
            resizeToAvoidBottomInset: false,
            backgroundColor: visual.canvas,
            body: Stack(
              fit: StackFit.expand,
              children: [
                const Positioned.fill(child: AutomationBackdrop()),
                NanoShellBarScope(
        slotId: 'bot_studio',
        child: SafeArea(
          top: true,
          bottom: false,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              14,
              6,
              14,
              nanoDockBottomReserve(context),
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: AutomationLayout.contentMaxWidth(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AutomationBackHeader(),
                      const SizedBox(height: 8),
                      BotStudioHeader(
                        visual: visual,
                        onCreateBot: _onCreateBot,
                        telegramBotActive: tgState.running,
                        onConfigureTelegramBot: () =>
                            TelegramBotConfigDialog.show(context),
                      ),
                      const SizedBox(height: 12),
                      BotStudioRoleFilters(
                        selectedRole: _filterRole,
                        visual: visual,
                        onSelected: (role) => setState(() => _filterRole = role),
                      ),
                      const SizedBox(height: 12),
                      botsAsync.when(
                        data: (bots) {
                          final filtered = _filterRole == null
                              ? bots
                              : bots.where((b) => b.role == _filterRole).toList();
                          if (filtered.isEmpty) {
                            return BotStudioEmptyState(visual: visual);
                          }
                          return Column(
                            children: [
                              for (final bot in filtered)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: BotCard(
                                    bot: bot,
                                    onEdit: () => _onEditBot(bot),
                                    onTest: () => BotTestDialog.show(context, bot),
                                    onToggleEnabled: (val) {
                                      ref.read(botsListProvider.notifier).saveBot(
                                        bot.copyWith(
                                          enabled: val,
                                          updatedAt: DateTime.now(),
                                        ),
                                      );
                                    },
                                    onDelete: () => ref
                                        .read(botsListProvider.notifier)
                                        .deleteBot(bot.id),
                                  ),
                                ),
                            ],
                          );
                        },
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        ),
                        error: (err, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Error: $err',
                              style: TextStyle(color: visual.textMuted, fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
              ],
            ),
          );
        },
      ),
    );
  }
}
