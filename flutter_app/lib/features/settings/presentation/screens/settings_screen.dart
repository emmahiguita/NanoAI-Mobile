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
import '../widgets/automation_runtime_settings_section.dart';
import '../widgets/automation_tools_settings_section.dart';
import '../widgets/ai_engine_settings_card.dart';
import '../widgets/appearance_settings_card.dart';
import '../widgets/device_permissions_section.dart';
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
    final state = ref.watch(settingsProvider);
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
              final col1 = [
                SettingsGroup(
                  key: const PageStorageKey('settings-appearance'),
                  label: 'Apariencia',
                  description: 'Tema, colores y efecto cristal',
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
                  description: 'Motor de IA y asistente flotante',
                  icon: NanoGlyphType.assistant,
                  cards: [
                    AiEngineSettingsCard(
                      state: state,
                      notifier: notifier,
                      colors: colors,
                    ),
                    const FloatingAssistantSection(),
                  ],
                ),
              ];

              const col2 = [
                SettingsGroup(
                  key: PageStorageKey('settings-automation'),
                  label: 'Automatización',
                  description: 'Ejecución y herramientas del agente',
                  icon: NanoGlyphType.automation,
                  cards: [
                    AutomationRuntimeSettingsSection(),
                    AutomationToolsSettingsSection(),
                  ],
                ),
                SettingsGroup(
                  key: PageStorageKey('settings-system'),
                  label: 'Sistema y permisos',
                  description: 'Accesos y permisos del dispositivo',
                  icon: NanoGlyphType.security,
                  cards: [DevicePermissionsSection()],
                ),
              ];

              return ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  14,
                  compact ? 4 : 10,
                  14,
                  bottomSafeClearance,
                ),
                children: [
                  SettingsHeaderSection(colors: colors),
                  const SizedBox(height: 10),
                  const SettingsNoticesSection(),
                  const AccountSettingsSection(),
                  const SizedBox(height: 6),
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    color: colors.outlineVariant.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 6),
                  if (twoColumns)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _sections(col1, colors)),
                        const SizedBox(width: 14),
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
