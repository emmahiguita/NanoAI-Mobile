import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';
import 'package:nanoai/features/desktop/vnc_client.dart';

import 'vnc_gesture_actions.dart';
import 'vnc_viewport_math.dart';

enum VncGestureMode { none, touch, pan, touchpad, pinch }

/// Controlador de gestos multitáctiles, zoom anclado al foco, pan y trackpad X11.
class VncGestureController {
  static const double minZoom = 0.10;
  static const double maxZoom = 5.00;

  DesktopPointerMode pointerMode = DesktopPointerMode.touch;
  DesktopFitMode fitMode = DesktopFitMode.fit;
  double zoom = 1.0;
  Offset panFb = Offset.zero;
  Offset cursorFb = Offset.zero;

  final VncGestureActions _actions = VncGestureActions();
  VncGestureMode _mode = VncGestureMode.none;
  int _activeMask = 0;
  Offset _dragTotal = Offset.zero;
  Offset? _lastPanFb;
  double _zoomAtStart = 1.0;
  Offset _panAtStart = Offset.zero;
  Offset _pinchStartFocal = Offset.zero;
  Timer? _longPressTimer;
  bool _longPressFired = false;
  bool _pinchScroll = false;
  bool _pinchZoomed = false;

  void dispose() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  double? fitScale(Size ws, int fbW, int fbH, bool init) =>
      VncViewportMath.fitScale(ws, fbW, fbH, init, fitMode);

  Offset clampPan(Offset p, Size? ws, int fbW, int fbH, bool init) =>
      VncViewportMath.clampPan(p, ws, fbW, fbH, init, fitMode, zoom);

  void onScaleStart(ScaleStartDetails d, Size ws, VncClient? client, int fbW, int fbH, bool init) {
    if (d.pointerCount >= 2) {
      _enterPinch(d.localFocalPoint);
      return;
    }
    if (pointerMode == DesktopPointerMode.pan) {
      _mode = VncGestureMode.pan;
      _panAtStart = panFb;
      _pinchStartFocal = d.localFocalPoint;
      return;
    }
    final inTouchpad = pointerMode == DesktopPointerMode.trackpad;
    _dragTotal = Offset.zero;
    _mode = inTouchpad ? VncGestureMode.touchpad : VncGestureMode.touch;
    if (inTouchpad) return;

    final fb = VncViewportMath.localToFb(d.localFocalPoint, ws, fbW, fbH, init, fitMode, zoom, panFb);
    if (fb == null) return;
    _activeMask = 0;
    cursorFb = fb;
    _lastPanFb = fb;
    client?.sendPointerEvent(fb.dx.round(), fb.dy.round(), 0);
    _longPressFired = false;
    _longPressTimer?.cancel();
    _longPressTimer = Timer(const Duration(milliseconds: 650), () {
      if (_mode != VncGestureMode.touch || _dragTotal.distance >= 18.0) return;
      _longPressFired = true;
      final p = _lastPanFb;
      if (p != null && client != null) {
        final px = p.dx.round(), py = p.dy.round();
        client.sendPointerEvent(px, py, 4);
        Future.delayed(const Duration(milliseconds: 40), () => client.sendPointerEvent(px, py, 0));
        HapticFeedback.mediumImpact();
      }
    });
  }

  void onScaleUpdate(
    ScaleUpdateDetails d,
    Size ws,
    VncClient? client,
    int fbW,
    int fbH,
    bool init,
    VoidCallback notifyChanged,
  ) {
    if (d.pointerCount >= 2 && _mode != VncGestureMode.pinch) {
      _enterPinch(d.localFocalPoint);
      _longPressTimer?.cancel();
      _activeMask = 0;
    }
    final fit = fitScale(ws, fbW, fbH, init);
    switch (_mode) {
      case VncGestureMode.pan:
        if (fit != null) {
          panFb = clampPan(panFb + (d.focalPointDelta / (fit * zoom)), ws, fbW, fbH, init);
          notifyChanged();
        }
        break;
      case VncGestureMode.pinch:
        if (d.pointerCount < 2 || fit == null) return;
        if (!_pinchScroll && !_pinchZoomed) {
          if ((d.scale - 1.0).abs() >= 0.05) {
            _pinchZoomed = true;
          } else if ((d.localFocalPoint.dy - _pinchStartFocal.dy).abs() > 24) {
            _pinchScroll = true;
          }
        }
        if (_pinchScroll) {
          final fb = VncViewportMath.localToFb(d.localFocalPoint, ws, fbW, fbH, init, fitMode, zoom, panFb);
          _actions.emitScroll(d.focalPointDelta.dy, fb, client);
          return;
        }
        final newZoom = (_zoomAtStart * d.scale).clamp(minZoom, maxZoom);
        var pan = VncViewportMath.panForZoomAround(
          _pinchStartFocal, _zoomAtStart, _panAtStart, newZoom, ws, fbW, fbH, init, fitMode,
        );
        pan += d.focalPointDelta / (fit * newZoom);
        zoom = newZoom;
        panFb = clampPan(pan, ws, fbW, fbH, init);
        notifyChanged();
        break;
      case VncGestureMode.touchpad:
        if (fit == null) return;
        final delta = d.focalPointDelta / (fit * zoom);
        _dragTotal += d.focalPointDelta;
        cursorFb = Offset((cursorFb.dx + delta.dx).clamp(0.0, fbW - 1.0), (cursorFb.dy + delta.dy).clamp(0.0, fbH - 1.0));
        client?.sendPointerEvent(cursorFb.dx.round(), cursorFb.dy.round(), 0);
        break;
      case VncGestureMode.touch:
        _dragTotal += d.focalPointDelta;
        if (_dragTotal.distance >= 18.0) {
          _longPressTimer?.cancel();
          _longPressFired = false;
          _activeMask = 1;
        }
        final fb = VncViewportMath.localToFb(d.localFocalPoint, ws, fbW, fbH, init, fitMode, zoom, panFb);
        if (fb != null && !_longPressFired) {
          cursorFb = fb;
          _lastPanFb = fb;
          if (_activeMask != 0) client?.sendPointerEvent(fb.dx.round(), fb.dy.round(), _activeMask);
        }
        break;
      case VncGestureMode.none:
        break;
    }
  }

  void onScaleEnd(VncClient? client) {
    switch (_mode) {
      case VncGestureMode.touch:
        _longPressTimer?.cancel();
        if (_longPressFired) {
          _longPressFired = false;
          _activeMask = 0;
          break;
        }
        final fb = _lastPanFb;
        if (fb != null && client != null) {
          if (_dragTotal.distance < 18.0) {
            _actions.sendTap(client, fb);
          } else if (_activeMask != 0) {
            client.sendPointerEvent(fb.dx.round(), fb.dy.round(), 0);
          }
        }
        _activeMask = 0;
        break;
      case VncGestureMode.touchpad:
        if (_dragTotal.distance < 18.0 && client != null) {
          final fx = cursorFb.dx.round(), fy = cursorFb.dy.round();
          client.sendPointerEvent(fx, fy, 1);
          Future.delayed(const Duration(milliseconds: 40), () => client.sendPointerEvent(fx, fy, 0));
          HapticFeedback.selectionClick();
        }
        break;
      case VncGestureMode.pan:
      case VncGestureMode.pinch:
        _pinchScroll = false;
        _pinchZoomed = false;
        break;
      case VncGestureMode.none:
        break;
    }
    _mode = VncGestureMode.none;
  }

  void _enterPinch(Offset focal) {
    _mode = VncGestureMode.pinch;
    _zoomAtStart = zoom;
    _panAtStart = panFb;
    _pinchStartFocal = focal;
    _pinchScroll = false;
    _pinchZoomed = false;
    _actions.resetScroll();
  }
}
