part of 'mcp_graph_components.dart';

/// Gestión unificada de gestos 3D: toque en orbes, arrastre, órbita, pinch-zoom y doble toque.
extension _McpSceneGestures on McpGraphSceneController {
  /// Impacto táctil frontal sobre el orbe o su píldora de título escalada por zoom.
  McpProjectedNode? hitTest(Offset localPos) {
    for (var i = projected.length - 1; i >= 0; i--) {
      final p = projected[i];
      final center = p.node.offset;
      if ((localPos - center).distance <= math.max(26.0, p.orbRadius * 1.32)) {
        return p;
      }
      final resolved = resolvedLabelRects[p.node.id];
      if (resolved != null) {
        if (resolved.inflate(4.0).contains(localPos)) return p;
        continue;
      }
      final labelOffset = (14.0 * p.scale).clamp(10.0, 26.0);
      final labelCenter = center + Offset(0, p.orbRadius + labelOffset);
      final halfW = (56.0 * (0.75 + 0.25 * zoom)).clamp(44.0, 88.0);
      final halfH = (14.0 * (0.75 + 0.25 * zoom)).clamp(12.0, 22.0);
      if ((localPos.dx - labelCenter.dx).abs() <= halfW &&
          (localPos.dy - labelCenter.dy).abs() <= halfH) {
        return p;
      }
    }
    return null;
  }

  /// Clasifica el inicio de gesto en pinch-zoom (2+ dedos), arrastre de nodo u órbita 3D.
  void handleScaleStart(ScaleStartDetails details) {
    _camAnimActive = false;
    _targetYaw = null;
    _targetPitch = null;
    _lastFocal = details.localFocalPoint;
    _lastPointerCount = details.pointerCount;

    if (details.pointerCount >= 2) {
      _gestureMode = _McpGestureMode.zoomPan;
      _gestureStartZoom = zoom;
      _gestureStartScale = 1.0;
      _gestureStartPan = pan;
      _gestureStartFocal = details.localFocalPoint;
    } else {
      final hit = hitTest(details.localFocalPoint);
      if (hit != null) {
        _gestureMode = _McpGestureMode.dragNode;
        draggedNodeId = hit.node.id;
        physics.beginDrag(hit.node.id);
      } else {
        _gestureMode = _McpGestureMode.orbit;
        yawVel = 0.0;
        pitchVel = 0.0;
      }
    }
    _commitSceneChange();
  }

  /// Actualiza zoom vectorial/pan, arrastre espacial 1:1 o rotación orbital sin conflictos.
  void handleScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2 &&
        (_gestureMode != _McpGestureMode.zoomPan || _lastPointerCount < 2)) {
      if (draggedNodeId != null) {
        physics.endDrag(draggedNodeId!, Offset.zero);
        draggedNodeId = null;
      }
      _gestureMode = _McpGestureMode.zoomPan;
      _gestureStartZoom = zoom;
      _gestureStartScale = details.scale <= 0.01 ? 1.0 : details.scale;
      _gestureStartPan = pan;
      _gestureStartFocal = details.localFocalPoint;
    }

    if (_gestureMode == _McpGestureMode.zoomPan) {
      if (details.pointerCount >= 2) {
        final relScale = details.scale / _gestureStartScale;
        final nextZoom = (_gestureStartZoom * relScale).clamp(
          McpGraphSceneController.minZoom,
          McpGraphSceneController.maxZoom,
        );
        final vpCenter = Offset(viewportSize.width * 0.5, viewportSize.height * 0.5);
        final anchor = _gestureStartFocal - vpCenter - _gestureStartPan;
        final ratio = nextZoom / _gestureStartZoom;
        pan = _clampPan(details.localFocalPoint - vpCenter - anchor * ratio, nextZoom);
        zoom = nextZoom;
        zoomNotifier.value = zoom;
      } else if (_lastPointerCount == 1) {
        final delta = details.localFocalPoint - _lastFocal;
        pan = _clampPan(pan + delta, zoom);
      }
    } else if (_gestureMode == _McpGestureMode.dragNode && draggedNodeId != null) {
      final delta = details.localFocalPoint - _lastFocal;
      final match = projected.where((p) => p.node.id == draggedNodeId).firstOrNull;
      final worldDelta = McpGraph3DProjection.screenDeltaToWorld(
        delta,
        yaw,
        pitch,
        match?.scale ?? zoom,
      );
      physics.updateDrag(draggedNodeId!, worldDelta);
    } else if (_gestureMode == _McpGestureMode.orbit) {
      final delta = details.localFocalPoint - _lastFocal;
      yaw += delta.dx * 0.0060;
      pitch = (pitch - delta.dy * 0.0050).clamp(-0.78, 0.78);
    }

    _lastPointerCount = details.pointerCount;
    _lastFocal = details.localFocalPoint;
    _reproject();
    _commitSceneChange();
  }

  /// Aplica inercia al soltar el gesto y libera el estado activo.
  void handleScaleEnd(ScaleEndDetails details) {
    final pxPerSec = details.velocity.pixelsPerSecond;
    if (_gestureMode == _McpGestureMode.dragNode && draggedNodeId != null) {
      final id = draggedNodeId!;
      final match = projected.where((p) => p.node.id == id).firstOrNull;
      draggedNodeId = null;
      final worldVel = McpGraph3DProjection.screenDeltaToWorld(
        pxPerSec,
        yaw,
        pitch,
        match?.scale ?? zoom,
      );
      physics.endDrag(id, worldVel);
    } else if (_gestureMode == _McpGestureMode.orbit) {
      yawVel = (pxPerSec.dx * 0.0045).clamp(-2.8, 2.8);
      pitchVel = (-pxPerSec.dy * 0.0038).clamp(-2.0, 2.0);
    }
    _gestureMode = _McpGestureMode.none;
    _lastPointerCount = 0;
    _commitSceneChange();
  }

  void handleDoubleTapDown(TapDownDetails details) {
    _lastDoubleTapPos = details.localPosition;
  }

  /// Doble toque sobre un orbe lo enfoca; en fondo vacío alterna zoom o centra.
  void handleDoubleTap() {
    final hit = hitTest(_lastDoubleTapPos);
    if (hit != null) {
      focusOnNode(hit);
      return;
    }
    if ((zoom - computeFitZoom()).abs() > 0.16 || pan.distance > 24.0) {
      centerView(resetAngles: false);
    } else {
      zoomBy(2.2 / zoom.clamp(0.25, 6.0), focalPoint: _lastDoubleTapPos);
    }
  }

  /// Despacha un toque simple sobre el nodo frontal impactado.
  void handleTapUp(TapUpDetails details, ValueChanged<McpGraphNode> onTap) {
    final hit = hitTest(details.localPosition);
    if (hit != null) onTap(hit.node);
  }

  /// Zoom continuo mediante rueda del ratón o trackpad centrado en el cursor.
  void handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final factor = event.scrollDelta.dy < 0 ? 1.18 : (1.0 / 1.18);
      zoomBy(factor, focalPoint: event.localPosition);
    }
  }
}
