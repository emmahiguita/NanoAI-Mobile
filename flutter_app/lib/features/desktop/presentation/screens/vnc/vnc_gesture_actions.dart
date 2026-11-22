import 'package:flutter/services.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

/// Acciones RFB discretas emitidas por gestos táctiles (scroll 2 dedos y tap/doble tap).
class VncGestureActions {
  DateTime? _lastTapTime;
  Offset? _lastTapFb;
  double _scrollAccum = 0;

  void resetScroll() => _scrollAccum = 0;

  void emitScroll(double dy, Offset? fb, VncClient? client) {
    _scrollAccum += dy;
    const notch = 40.0;
    while (_scrollAccum <= -notch) {
      _scrollAccum += notch;
      if (fb != null && client != null) {
        client.sendPointerEvent(fb.dx.round(), fb.dy.round(), 8);
        client.sendPointerEvent(fb.dx.round(), fb.dy.round(), 0);
      }
    }
    while (_scrollAccum >= notch) {
      _scrollAccum -= notch;
      if (fb != null && client != null) {
        client.sendPointerEvent(fb.dx.round(), fb.dy.round(), 16);
        client.sendPointerEvent(fb.dx.round(), fb.dy.round(), 0);
      }
    }
  }

  void sendTap(VncClient client, Offset fb) {
    final now = DateTime.now();
    final isDouble = _lastTapTime != null &&
        now.difference(_lastTapTime!).inMilliseconds < 380 &&
        _lastTapFb != null &&
        (fb - _lastTapFb!).distance < 24.0;
    final fx = fb.dx.round(), fy = fb.dy.round();
    client.sendPointerEvent(fx, fy, 1);
    Future.delayed(const Duration(milliseconds: 40), () {
      client.sendPointerEvent(fx, fy, 0);
      if (isDouble) {
        Future.delayed(const Duration(milliseconds: 40), () {
          client.sendPointerEvent(fx, fy, 1);
          Future.delayed(const Duration(milliseconds: 40), () => client.sendPointerEvent(fx, fy, 0));
        });
      }
    });
    _lastTapTime = now;
    _lastTapFb = fb;
    HapticFeedback.selectionClick();
  }
}
