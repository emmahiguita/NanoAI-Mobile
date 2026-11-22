// nano_floating_suggestion_text.dart — Texto flotante 3D azul animado sin bordes (< 115 líneas).
// QUÉ HACE: Renderiza cada opción sugerida como texto flotante limpio (sin borde ni caja azul)
//   con profundidad 3D multicapa, gradiente azul cobalto-cian y brillo especular animado.
// CÓMO FUNCIONA: Combina ShaderMask de gradiente animado finito (al aparecer o seleccionar),
//   sombras 3D en capas y NanoPressScale, respetando MediaQuery.disableAnimationsOf(context).
// POR QUÉ: Reemplaza el ActionChip con borde azul por una pieza flotante profesional y fluida.
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/theme/nano_motion_expressions.dart';
import '../../../../core/widgets/navigation/nano_owl_vector_icon.dart';

class NanoFloatingSuggestionText extends StatefulWidget {
  const NanoFloatingSuggestionText({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.isDark,
    required this.isLandscape,
    required this.onPressed,
  });

  final String label;
  final String semanticsLabel;
  final bool selected;
  final bool isDark;
  final bool isLandscape;
  final VoidCallback onPressed;

  @override
  State<NanoFloatingSuggestionText> createState() =>
      _NanoFloatingSuggestionTextState();
}

class _NanoFloatingSuggestionTextState extends State<NanoFloatingSuggestionText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheen;

  @override
  void initState() {
    super.initState();
    _sheen = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant NanoFloatingSuggestionText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label ||
        oldWidget.selected != widget.selected) {
      _sheen.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final fontSize = widget.isLandscape ? 12.5 : 13.5;

    return Semantics(
      label: widget.semanticsLabel,
      button: true,
      selected: widget.selected,
      child: NanoPressScale(
        onPressed: widget.onPressed,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: widget.selected
                      ? NanoStateFadeIcon(
                          stateId: widget.selected,
                          icon: Icons.check_circle_rounded,
                          size: 15,
                          color: widget.isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF0284C7),
                        )
                      : NanoOwlVectorIcon(
                          width: 16,
                          height: 14,
                          color: widget.isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF0284C7),
                        ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: _build3dBlueText(
                    fontSize: fontSize,
                    reduced: reduced,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Renderiza el texto con extrusión 3D nítida en capas separadas de la cara azul.
  Widget _build3dBlueText({required double fontSize, required bool reduced}) {
    final style = TextStyle(
      fontFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.15,
      height: 1.2,
    );
    final extrudeTop =
        widget.isDark ? const Color(0xFF075985) : const Color(0xFF1E40AF);
    final extrudeDeep =
        widget.isDark ? const Color(0xFF082F49) : const Color(0xFF172554);
    final palette = widget.isDark
        ? const [Color(0xFF93C5FD), Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF1D4ED8)]
        : const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF1D4ED8), Color(0xFF1E3A8A)];
    final shadowLayer = style.copyWith(
      color: Colors.transparent,
      shadows: [
        Shadow(
          blurRadius: 5,
          color: const Color(0xFF020617).withValues(alpha: widget.isDark ? 0.85 : 0.25),
        ),
      ],
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.translate(offset: const Offset(0, 3.2), child: _plainText(shadowLayer)),
        Transform.translate(offset: const Offset(0, 1.8), child: _plainText(style.copyWith(color: extrudeDeep))),
        Transform.translate(offset: const Offset(0, 0.9), child: _plainText(style.copyWith(color: extrudeTop))),
        AnimatedBuilder(
          animation: _sheen,
          builder: (context, _) {
            final t = reduced
                ? 1.0
                : NanoMotionCurves.emphasized.transform(_sheen.value);
            final blueFace = ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: palette,
                stops: const [0.0, 0.35, 0.72, 1.0],
              ).createShader(bounds),
              child: _plainText(style.copyWith(color: Colors.white)),
            );
            if (t >= 0.99) return blueFace;
            final center = -0.3 + (1.6 * t);
            return ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  const Color(0xFFE0F2FE).withValues(alpha: 0.65),
                  Colors.transparent,
                ],
                stops: [
                  (center - 0.18).clamp(0.0, 1.0),
                  center.clamp(0.0, 1.0),
                  (center + 0.18).clamp(0.0, 1.0),
                ],
              ).createShader(bounds),
              child: blueFace,
            );
          },
        ),
      ],
    );
  }

  Widget _plainText(TextStyle style) => Text(
    widget.label,
    softWrap: true,
    style: style,
  );
}
