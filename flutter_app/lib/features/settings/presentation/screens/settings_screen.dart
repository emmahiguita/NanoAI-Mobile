import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/app_providers.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../widgets/account_settings_card.dart';
import '../widgets/automation_agents_settings_section.dart';
import '../widgets/automation_runtime_settings_section.dart';
import '../widgets/automation_tools_settings_section.dart';
import '../widgets/ai_engine_settings_card.dart';
import '../widgets/appearance_settings_card.dart';
import '../widgets/desktop_system_status_card.dart';
import '../widgets/floating_assistant_section.dart';
import '../widgets/glass_settings_card.dart';
import '../widgets/settings_group.dart';
import '../widgets/settings_header_section.dart';
import '../widgets/settings_notices_section.dart';

/// Ajustes por categoría dentro del área de contenido del shell.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Construye accesos plegables por finalidad con holgura segura bajo el dock.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Suscribe la vista solo a las preferencias realmente renderizadas en Ajustes.
    ref.watch(
      settingsProvider.select(
        (s) => (
          s.themeMode,
          s.glassEnabled,
          s.glassClarity,
          s.glassOpacity,
          s.glassBlur,
          s.temperature,
          s.topP,
          s.maxTokens,
          s.voiceEnabled,
        ),
      ),
    );
    final state = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final colors = NanoThemeExtension.of(context).colors;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomSafeClearance = math.max(
      isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
      MediaQuery.paddingOf(context).bottom + 20.0,
    );

    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: TextStyle(
          fontFamily: 'Inter',
          color: colors.onSurface,
          decoration: TextDecoration.none,
        ),
        child: SafeArea(
          top: true,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
              final twoColumns =
                  constraints.maxWidth >= NanoBreakpoints.compactMax * scale;
              final compact = NanoBreakpoints.isShort(constraints.maxHeight);

              // Grupos por finalidad; el orden va de lo visual a lo técnico.
              final activeThemeLabel = NanoThemeCatalog.normalize(state.themeMode);
              final col1 = [
                SettingsGroup(
                  key: const PageStorageKey('settings-appearance'),
                  label: 'Apariencia',
                  description:
                      '$activeThemeLabel · ${state.glassEnabled ? "Cristal activo" : "Sólido"}',
                  icon: NanoGlyphType.tuning,
                  cards: [
                    AppearanceSettingsCard(
                      colors: colors,
                      currentThemeMode: state.themeMode,
                      onThemeChanged: notifier.setThemeMode,
                    ),
                    GlassSettingsCard(
                      state: state,
                      notifier: notifier,
                      colors: colors,
                    ),
                  ],
                ),
                SettingsGroup(
                  key: const PageStorageKey('settings-assistant'),
                  label: 'Asistente e IA',
                  description:
                      'Creatividad ${state.temperature.toStringAsFixed(1)} · '
                      '${state.voiceEnabled ? "Voz activa" : "Solo texto"}',
                  icon: NanoGlyphType.assistant,
                  cards: [
                    AiEngineSettingsCard(
                      state: state,
                      notifier: notifier,
                      colors: colors,
                    ),
                  ],
                ),
              ];

              final col2 = [
                const SettingsGroup(
                  key: PageStorageKey('settings-automation'),
                  label: 'Agentes y Mensajería',
                  description: 'Personal, Negocio, canales y segundo plano',
                  icon: NanoGlyphType.automation,
                  cards: [
                    AutomationAgentsSettingsSection(),
                    AutomationRuntimeSettingsSection(),
                  ],
                ),
                buildPlatformSystemSettingsGroup(),
                const SettingsGroup(
                  key: PageStorageKey('settings-advanced'),
                  label: 'Avanzado y diagnóstico',
                  description: 'Consola de desarrollo y segundo plano',
                  icon: NanoGlyphType.terminal,
                  cards: [AutomationToolsSettingsSection()],
                ),
              ];

              return ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  twoColumns ? 24 : 14,
                  compact ? 4 : 10,
                  twoColumns ? 24 : 14,
                  bottomSafeClearance,
                ),
                children: [
                  SettingsHeaderSection(colors: colors),
                  const SizedBox(height: 10),
                  const SettingsNoticesSection(),
                  const AccountSettingsSection(),
                  if (!isNanoDesktopHost) ...[
                    const SizedBox(height: 6),
                    const FloatingAssistantSection(),
                  ],
                  const SizedBox(height: 6),
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    color: colors.outlineVariant.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 8),
                  if (twoColumns)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _sections(col1, colors)),
                        SizedBox(width: constraints.maxWidth >= 900 ? 22 : 14),
                        Expanded(child: _sections(col2, colors)),
                      ],
                    )
                  else
                    _sections([...col1, ...col2], colors),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Separa las categorías con divisores sutiles al estilo de Inicio.
  Widget _sections(List<Widget> groups, NanoColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0)
          Divider(
            height: 1,
            thickness: 0.6,
            indent: 54,
            color: colors.outlineVariant.withValues(alpha: 0.25),
          ),
        groups[i],
      ],
    ],
  );
}
