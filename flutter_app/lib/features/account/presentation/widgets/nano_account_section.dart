import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/glass_surface.dart';

/// Jerarquía común: un título y una superficie por sección, sin tarjetas anidadas.
class NanoAccountSection extends StatelessWidget {
  const NanoAccountSection({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  /// Usa los tokens del tema activo y divisores discretos entre opciones.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Text(title, style: TextStyle(fontSize: 13,
            fontWeight: FontWeight.w600, color: colors.onSurfaceVariant)),
        ),
        GlassSurface(
          radius: 18, borderWidth: 0, interactive: false, padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 0.5, indent: 51,
                endIndent: 14, color: colors.outlineVariant),
              children[i],
            ],
          ]),
        ),
      ]),
    );
  }
}