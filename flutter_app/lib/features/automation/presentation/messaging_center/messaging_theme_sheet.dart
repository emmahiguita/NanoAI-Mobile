import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

part 'messaging_theme_tile.part.dart';

/// Abre la ventana flotante Glassed para seleccionar el tema universal del panel.
Future<void> showMessagingThemeSheet(BuildContext context, WidgetRef ref) {
  return showNanoGlassWindow<void>(
    context: context,
    builder: (sheetContext) => const _MessagingThemeDialogBody(),
  );
}

class _MessagingThemeDialogBody extends ConsumerWidget {
  const _MessagingThemeDialogBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = NanoPaletteBrightness.isDark(colors);
    final activeId = NanoThemeCatalog.normalize(
      ref.watch(settingsProvider.select((s) => s.themeMode)),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.palette_rounded,
                  size: 18,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tema Visual del Panel',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      'Aplica cualquiera de los temas globales en toda la app.',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final spec in NanoThemeCatalog.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ThemeOptionTile(
                title: spec.id,
                subtitle: spec.description,
                icon: spec.icon,
                accentColor: spec.previewAccent,
                isSelected: activeId == spec.id,
                isDark: isDark,
                colors: colors,
                onTap: () {
                  HapticFeedback.mediumImpact();
                  ref.read(settingsProvider.notifier).setThemeMode(spec.id);
                  Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}
