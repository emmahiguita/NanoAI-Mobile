import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import 'nano_glyph_painter.dart';
import 'nano_glyph_types.dart';
import 'nano_nav_tokens.dart';

export 'nano_glyph_painter.dart' show NanoGlyph;
export 'nano_glyph_types.dart' show NanoGlyphType, NanoIconState;

/// Componente centralizado de iconografía Nano Design System v1.
///
/// Qué hace: renderiza [NanoGlyph] con color semántico de tema, resplandor
/// opcional cuando está activo/seleccionado y micro-resorte táctil
/// (1.0 → 0.965 → 1.0) al pulsar.
/// Cómo funciona: respeta `MediaQuery.disableAnimationsOf(context)` para
/// movimiento reducido y delega el trazado vectorial a [NanoGlyph].
class NanoIcon extends StatefulWidget {
  const NanoIcon({
    super.key,
    required this.type,
    this.color,
    this.size = 22,
    this.strokeWidth = 1.75,
    this.glow,
    this.state = NanoIconState.normal,
    this.onTap,
  });

  final NanoGlyphType type;
  final Color? color;
  final double size;
  final double strokeWidth;
  final bool? glow;
  final NanoIconState state;
  final VoidCallback? onTap;

  @override
  State<NanoIcon> createState() => _NanoIconState();
}

class _NanoIconState extends State<NanoIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scale = Tween<double>(
      begin: 1.0,
      end: 0.965,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    if (widget.onTap != null &&
        widget.state != NanoIconState.disabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      _anim.forward();
    }
  }

  void _onTapUp(TapUpDetails _) {
    if (_anim.value > 0) _anim.reverse();
  }

  void _onTapCancel() {
    if (_anim.value > 0) _anim.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final themeColors = Theme.of(context).extension<NanoThemeExtension>()?.colors;
    final themeColor =
        themeColors?.accent ?? NanoNavTokens.activeAccent(brightness);
    final effectiveColor = widget.color ??
        switch (widget.state) {
          NanoIconState.selected || NanoIconState.active => themeColor,
          NanoIconState.disabled => Colors.grey.withValues(alpha: 0.4),
          NanoIconState.normal =>
            brightness == Brightness.dark
                ? const Color(0xFFE6EDF6)
                : const Color(0xFF0F172A),
        };
    final effectiveGlow = widget.glow ??
        (widget.state == NanoIconState.active ||
            widget.state == NanoIconState.selected);

    final iconWidget = NanoGlyph(
      type: widget.type,
      color: effectiveColor,
      size: widget.size,
      strokeWidth: widget.strokeWidth,
      glow: effectiveGlow,
    );

    if (widget.onTap == null) return iconWidget;
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.state == NanoIconState.disabled ? null : widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: iconWidget,
      ),
    );
  }
}
