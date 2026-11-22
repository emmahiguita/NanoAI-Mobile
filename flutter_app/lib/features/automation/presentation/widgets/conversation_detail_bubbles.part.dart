part of 'conversation_detail_sheet.dart';

/// [ConversationDetailBubbles] — Burbujas estilo Liquid Glass conectadas al tema real del sistema (< 160 líneas).
// QUÉ HACE: Renderiza mensajes entrantes y salientes adaptando colores cromáticos a los tokens reales de Nano AI.
// CÓMO FUNCIONA: Usa visual.accent y visual.resolvedColors para componer gradientes y transparencias reactivas al tema.
// POR QUÉ: Asegura que el chat se transforme coherentemente con cualquier tema elegido por el usuario (Oscuro, Claro, Grisáceo).
extension ConversationDetailBubbles on _ConversationDetailSheetState {
  Color _getSenderColor(String sender) {
    const colors = [
      Color(0xFF38BDF8),
      Color(0xFF34D399),
      Color(0xFFA78BFA),
      Color(0xFFFBBF24),
      Color(0xFFF472B6),
      Color(0xFF2DD4BF),
    ];
    return colors[sender.hashCode.abs() % colors.length];
  }

  /// Presenta la evidencia del mensaje y ajusta el remitente al ancho real.
  Widget _buildChatBubble(
    ConversationMemoryEntry entry,
    bool isInbound,
    AutomationVisualPalette visual,
  ) {
    final sender = entry.sender;
    final timestampMs = entry.atMs;
    final colors = visual.resolvedColors;
    final themeExt = NanoThemeExtension.of(context);
    final tier = NanoDevicePerformanceTier.instance;
    // Evita N pasadas de BackdropFilter GPU por cada burbuja visible al scrollear chats.
    final useBubbleBlur = themeExt.glassEnabled && tier.isHighRam;
    final blurSigma = useBubbleBlur
        ? (themeExt.glassBlur * 0.7).clamp(6.0, tier.maxGlassBlurSigma)
        : 0.0;

    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isInbound ? 3 : 18),
      bottomRight: Radius.circular(isInbound ? 18 : 3),
    );

    final outboundTop = visual.accent;
    final outboundBottom = colors.primary;

    final bubbleBody = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 8.5,
      ),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: isInbound
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: visual.isDark
                    ? [
                        colors.surfaceVariant.withValues(
                          alpha: useBubbleBlur ? 0.45 : 0.78,
                        ),
                        colors.surface.withValues(
                          alpha: useBubbleBlur ? 0.60 : 0.88,
                        ),
                      ]
                    : [
                        colors.surface.withValues(alpha: 0.94),
                        colors.surfaceVariant.withValues(alpha: 0.88),
                      ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  outboundTop.withValues(alpha: 0.88),
                  outboundBottom.withValues(alpha: 0.96),
                ],
              ),
        border: Border.all(
          color: isInbound
              ? colors.glassBorder.withValues(
                  alpha: visual.isDark ? 0.22 : 0.35,
                )
              : Colors.white.withValues(alpha: 0.35),
          width: 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: isInbound
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.item.isGroup &&
              isInbound &&
              sender.isNotEmpty &&
              sender != widget.item.displayName) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_rounded,
                  size: 11,
                  color: _getSenderColor(sender),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    sender,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _getSenderColor(sender),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
          ],
          ConversationMediaBubble(
            text: entry.text,
            isInbound: isInbound,
            visual: visual,
            timestampMs: timestampMs,
            eventId: entry.eventId,
            attachments: entry.attachments,
            allowLegacyLocalPaths:
                entry.kind == ConversationMemoryEntryKind.outboundDispatched,
          ),
          const SizedBox(height: 2),
          MessageEventTime(
            timestampMs: timestampMs,
            color: isInbound
                ? visual.textMuted
                : visual.onAccent.withValues(alpha: 0.80),
          ),
        ],
      ),
    );

    return RepaintBoundary(
      child: ConversationBubbleMotion(
        eventId: entry.eventId,
        isInbound: isInbound,
        child: Align(
          alignment: isInbound ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            constraints: BoxConstraints(
              maxWidth:
                  MediaQuery.of(context).size.width * (isLandscape ? 0.62 : 0.78),
            ),
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: isInbound
                      ? visual.shadow.withValues(alpha: visual.isDark ? 0.20 : 0.04)
                      : visual.accent.withValues(
                          alpha: visual.isDark ? 0.25 : 0.18,
                        ),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: blurSigma > 0
                  ? BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                      child: bubbleBody,
                    )
                  : bubbleBody,
            ),
          ),
        ),
      ),
    );
  }
}
