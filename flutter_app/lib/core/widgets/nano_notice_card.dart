// nano_notice_card.dart — Ciclo de vida, animación y gesto de cierre para NanoNotice.
import 'dart:async';
import 'package:flutter/material.dart';
import 'nano_notice.dart';
import 'nano_notice_content.dart';

/// Envuelve [NanoNoticeContent] con animación de entrada/salida, temporizador
/// de auto-descarte y gesto vertical para cerrarlo sin bloquear el dock.
class NanoNoticeCard extends StatefulWidget {
  const NanoNoticeCard({
    super.key,
    required this.title,
    required this.kind,
    required this.duration,
    required this.onDismissed,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final NanoNoticeKind kind;
  final Duration duration;
  final VoidCallback onDismissed;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<NanoNoticeCard> createState() => NanoNoticeCardState();
}

class NanoNoticeCardState extends State<NanoNoticeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _autoDismiss;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 190),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(curved);
    _fade = curved;
    _controller.forward();
    if (widget.duration > Duration.zero) {
      _autoDismiss = Timer(widget.duration, dismiss);
    }
  }

  /// Cierra la tarjeta con animación inversa antes de remover el OverlayEntry.
  Future<void> dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    _autoDismiss?.cancel();
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _controller.reverse();
    }
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top + 10;
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    final card = Dismissible(
      key: ValueKey('${widget.title}_${widget.kind.name}'),
      direction: DismissDirection.up,
      onDismissed: (_) {
        _autoDismiss?.cancel();
        _closing = true;
        widget.onDismissed();
      },
      child: NanoNoticeContent(
        title: widget.title,
        message: widget.message,
        kind: widget.kind,
        actionLabel: widget.actionLabel,
        onAction: widget.onAction,
        onDismiss: dismiss,
      ),
    );

    return Positioned(
      top: topPad,
      left: 14,
      right: 14,
      child: Center(
        child: disableMotion
            ? card
            : FadeTransition(
                opacity: _fade,
                child: SlideTransition(position: _slide, child: card),
              ),
      ),
    );
  }
}
