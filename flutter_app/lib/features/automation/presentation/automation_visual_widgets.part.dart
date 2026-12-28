part of 'automation_visual_theme.dart';

/// Tarjeta de superficie de Automatización que delega en [GlassSurface]
/// universal para proporcionar el mismo efecto iOS Frosted Liquid Glass y
/// respuesta elástica en toda la aplicación.
class AutomationSurfaceCard extends StatelessWidget {
  const AutomationSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    this.radius = 24,
    this.blurSigma = 18,
    this.surfaceTint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final double blurSigma;

  /// Tinte opcional del inicio; conserva la paleta de las demás pantallas.
  final Color? surfaceTint;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return GlassSurface(
      radius: radius,
      blur: blurSigma,
      padding: padding,
      tint: surfaceTint ?? visual.resolvedColors.surface,
      onTap: onTap,
      child: child,
    );
  }
}

class AutomationSectionLabel extends StatelessWidget {
  const AutomationSectionLabel(
    this.label, {
    super.key,
    this.uppercase = false,
    this.fontSize,
  });

  final String label;
  final bool uppercase;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final text = uppercase ? label.toUpperCase() : label;
    return Padding(
      padding: EdgeInsets.only(left: 2, bottom: uppercase ? 8 : 10, top: 14),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Inter',
          color: uppercase
              ? visual.textMuted.withValues(alpha: 0.88)
              : visual.text,
          fontSize: fontSize ?? (uppercase ? 11.0 : 16.0),
          fontWeight: uppercase ? FontWeight.w600 : FontWeight.w700,
          letterSpacing: uppercase ? 1.2 : -0.2,
        ),
      ),
    );
  }
}

/// Marca NANO AI única del módulo (DRY): 'NANO ' en color de texto, 'AI' en
/// accent.
class AutomationBrand extends StatelessWidget {
  const AutomationBrand({super.key, this.fontSize = 23, this.letterSpacing = 1.6});

  final double fontSize;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'Inter',
          color: visual.text,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: letterSpacing,
        ),
        children: [
          const TextSpan(text: 'NANO '),
          TextSpan(
            text: 'AI',
            style: TextStyle(color: NanoTextColors.forText(visual.accent, visual.resolvedColors)),
          ),
        ],
      ),
    );
  }
}

/// Cabecera de sub-pantalla del módulo: 52px, botón atrás a la izquierda y
/// marca alineada al inicio.
class AutomationBackHeader extends StatelessWidget {
  const AutomationBackHeader({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          Semantics(
            label: 'Atrás',
            button: true,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 24),
            ),
          ),
          const AutomationBrand(),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Fondo compartido unificado — replica exactamente el fondo oficial de Inicio
/// (`MessagingAmbientBackdrop` sobre `baseColor`) en Skills, Tienda, Bot Studio y Biblioteca.
class AutomationBackdrop extends StatelessWidget {
  const AutomationBackdrop({super.key, this.scrimOpacity, this.useImage = false});

  final double? scrimOpacity;
  final bool useImage;

  @override
  Widget build(BuildContext context) {
    final resolvedColors = NanoThemeExtension.maybeOf(context)?.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? (resolvedColors?.background ?? const Color(0xFF07080B))
        : const Color(0xFFF8FAFC);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: ColoredBox(color: baseColor)),
        MessagingAmbientBackdrop(isDark: isDark),
      ],
    );
  }
}
