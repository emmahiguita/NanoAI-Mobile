import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../application/database_studio_controller.dart';

/// Cambia entre tablas de la fuente activa sin duplicar las acciones de importación.
class DatabaseTableSelector extends StatelessWidget {
  const DatabaseTableSelector({
    super.key,
    required this.state,
    required this.controller,
    required this.colors,
  });

  final DatabaseStudioState state;
  final DatabaseStudioController controller;
  final NanoColors colors;

  /// Mantiene los nombres y el acceso a todas las tablas al reducirse el ancho.
  @override
  Widget build(BuildContext context) {
    if (state.tables.isEmpty) return const SizedBox.shrink();
    return ColoredBox(
      color: colors.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            for (final table in state.tables.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                    side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  avatar: Icon(
                    table.isGoogleSheet
                        ? Icons.cloud_outlined
                        : Icons.table_rows_outlined,
                  ),
                  label: Text(table.name.replaceAll('_', ' ')),
                  selected: table.name == state.selectedTableName,
                  onSelected: state.isLoading
                      ? null
                      : (_) => controller.selectTable(table.name),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
