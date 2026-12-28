// nano_notice_content.dart — Contenido visual Liquid Glass para NanoNoticeCard.
import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';
import '../theme/nano_icons.dart';
import 'glass_surface.dart';
import 'nano_notice.dart';

/// Renderiza la píldora flotante [GlassSurface] con icono semántico, texto y
/// acciones opcionales, garantizando contraste WCAG AA y soporte de lectura.
class NanoNoticeContent extends StatelessWidget {
  const NanoNoticeContent({
    super.key,
    required this.title,
    required this.kind,
    required this.onDismiss,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final NanoNoticeKind kind;
  final VoidCallback onDismiss;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final accent = _accentFor(kind, colors);
    final textAccent = NanoTextColors.forText(accent, colors);

    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        liveRegion: true,
        label: message == null ? title : '$title. $message',
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: GlassSurface(
              radius: 18,
              interactive: false,
              tint: colors.surface.withValues(alpha: 0.96),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _LeadingBadge(kind: kind, accent: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                      if (message != null && message!.trim().isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          message!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSurface.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(width: 6),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: textAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      onAction?.call();
                      onDismiss();
                    },
                    child: Text(
                      actionLabel!,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
                IconButton(
                  tooltip: 'Cerrar aviso',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  color: colors.onSurfaceVariant,
                  onPressed: onDismiss,
                  icon: const Icon(NanoIcons.close),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  /// Selecciona el color semántico del contrato [NanoColors] según el estado.
  Color _accentFor(NanoNoticeKind kind, NanoColors colors) => switch (kind) {
    NanoNoticeKind.success => colors.success,
    NanoNoticeKind.warning => colors.warning,
    NanoNoticeKind.error => colors.error,
    NanoNoticeKind.progress || NanoNoticeKind.info => colors.info,
  };
}

class _LeadingBadge extends StatelessWidget {
  const _LeadingBadge({required this.kind, required this.accent});

  final NanoNoticeKind kind;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: accent,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: kind == NanoNoticeKind.progress
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Icon(_iconFor(kind), size: 16, color: Colors.white),
    );
  }

  IconData _iconFor(NanoNoticeKind kind) => switch (kind) {
    NanoNoticeKind.success => NanoIcons.checkCircleFilled,
    NanoNoticeKind.warning => NanoIcons.warning,
    NanoNoticeKind.error => NanoIcons.error,
    NanoNoticeKind.info || NanoNoticeKind.progress => NanoIcons.info,
  };
}
