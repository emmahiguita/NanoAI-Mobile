import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../automation_visual_theme.dart';

part 'product_form_field.part.dart';
part 'product_inventory_fields.part.dart';

/// Encabezado discreto en mayúsculas estilo iOS Inset Grouped.
class ProductFormHeading extends StatelessWidget {
  const ProductFormHeading({
    super.key,
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          title.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.75,
            color: visual.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Contenedor agrupado estilo iOS Inset Grouped con separadores finos entre filas.
class NanoFormSection extends StatelessWidget {
  const NanoFormSection({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final dividerColor = visual.line.withValues(alpha: 0.45);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: visual.isDark
            ? Colors.white.withValues(alpha: 0.05)
            : visual.cardStart,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 0.5,
                  indent: 16,
                  color: dividerColor,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Error de persistencia discreto y accesible al inicio del formulario.
class ProductFormError extends StatelessWidget {
  const ProductFormError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: NanoSpacing.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.error.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.error.withValues(alpha: 0.45)),
        ),
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(fontSize: 12.5, color: colors.error),
          ),
        ),
      ),
    );
  }
}
