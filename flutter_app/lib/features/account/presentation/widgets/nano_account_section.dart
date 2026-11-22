import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Jerarquía común: título y filas limpias sin tarjeta ni contenedores pesados.
class NanoAccountSection extends StatelessWidget {
  const NanoAccountSection({
    super.key,
    this.title = '',
    required this.children,
  });

  final String title;
  final List<Widget> children;

  /// Usa los tokens del tema activo y divisores discretos entre opciones.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Padding(
      padding: EdgeInsets.only(top: title.isEmpty ? 8 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.5,
                indent: 51,
                endIndent: 14,
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}
