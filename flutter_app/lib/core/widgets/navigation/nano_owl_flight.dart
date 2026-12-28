import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/nano_motion.dart';
import 'nano_navigation_owl_face.dart';
import 'nano_owl_living_controller.dart';

part 'nano_owl_flight_view.part.dart';
part 'nano_owl_flight_session.part.dart';
part 'nano_owl_landing_motion.part.dart';

/// Distingue la cara dentro del panel de su acceso cuando el drawer está cerrado.
enum NanoOwlAnchorRole { dock, drawerAccess, drawerPanel }

final nanoOwlFlightProvider = Provider<NanoOwlFlightCoordinator>((ref) {
  final coordinator = NanoOwlFlightCoordinator(
    ref.read(nanoOwlLivingProvider.notifier),
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

/// Registra las caras visibles y conserva un solo vuelo al desmontarse el origen.
class NanoOwlFlightCoordinator {
  NanoOwlFlightCoordinator(this._living);

  final NanoOwlLivingController _living;
  final hidden = ValueNotifier(false);
  final _anchors = <_NanoOwlFlightAnchorState>{};
  NanoOwlFlight? _current;

  /// Mide juntos el rostro y el primer punto de contacto en el overlay raíz.
  NanoOwlFlight? begin(
    BuildContext context,
    GlobalKey face,
    Brightness brightness,
    DragStartDetails details,
  ) {
    if (_current != null) return null;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return null;
    final rect = _measure(face.currentContext, overlay);
    final pointer = _pointerInOverlay(overlay, details.globalPosition);
    if (rect == null || pointer == null) return null;
    final flight = NanoOwlFlight._(
      this,
      overlay,
      rect,
      brightness,
      pointer,
      details.sourceTimeStamp,
    );
    _current = flight;
    flight._insert();
    hidden.value = true;
    return flight;
  }

  /// Quita del gesto los cambios de escala y traslación del botón de origen.
  Offset? _pointerInOverlay(OverlayState overlay, Offset global) {
    final surface = overlay.context.findRenderObject();
    if (surface is! RenderBox || !surface.attached || !surface.hasSize) {
      return null;
    }
    final point = surface.globalToLocal(global);
    return point.isFinite ? point : null;
  }

  /// Lee la geometría efectiva, incluidos el área segura y los desplazamientos.
  Rect? _measure(BuildContext? context, OverlayState overlay) {
    final face = context?.findRenderObject();
    final surface = overlay.context.findRenderObject();
    if (face is! RenderBox ||
        surface is! RenderBox ||
        !face.attached ||
        !face.hasSize ||
        face.size.isEmpty) {
      return null;
    }
    final topLeft = surface.globalToLocal(face.localToGlobal(Offset.zero));
    final end = surface.globalToLocal(
      face.localToGlobal(face.size.bottomRight(Offset.zero)),
    );
    if (!topLeft.isFinite || !end.isFinite) return null;
    return Rect.fromPoints(topLeft, end);
  }

  /// Busca el anclaje activo y lo mantiene dentro del área segura del overlay.
  Rect? _destination(NanoOwlAnchorRole role, OverlayState overlay) {
    for (final anchor in _anchors.toList().reversed) {
      if (anchor.widget.role != role || !anchor._visible) continue;
      final rect = _measure(anchor.context, overlay);
      if (rect != null) return _clampBoundsToViewport(overlay, rect);
    }
    return null;
  }

  /// Retira el overlay y restituye la cara que corresponda a la navegación actual.
  void _finish(
    NanoOwlFlight flight, {
    bool cancelled = false,
    bool landed = false,
  }) {
    if (!identical(_current, flight)) return;
    _current = null;
    flight._remove();
    hidden.value = false;
    _living.endGestureMotion(flight, cancelled: cancelled, landed: landed);
  }

  /// Desmonta cualquier vuelo activo cuando se destruye el ámbito de la app.
  void dispose() {
    _current?._remove();
    _current = null;
    hidden.dispose();
  }
}

/// Mantiene medible el rostro final y pausa sus animaciones mientras vuela otro.
class NanoOwlFlightAnchor extends ConsumerStatefulWidget {
  const NanoOwlFlightAnchor({
    super.key,
    required this.role,
    required this.child,
  });

  final NanoOwlAnchorRole role;
  final Widget child;

  @override
  ConsumerState<NanoOwlFlightAnchor> createState() =>
      _NanoOwlFlightAnchorState();
}

class _NanoOwlFlightAnchorState extends ConsumerState<NanoOwlFlightAnchor> {
  late final _coordinator = ref.read(nanoOwlFlightProvider);
  bool _visible = false;

  /// Registra este rostro durante su vida en el árbol.
  @override
  void initState() {
    super.initState();
    _coordinator._anchors.add(this);
  }

  /// Excluye cabeceras ocultas y rutas que permanecen montadas debajo de otra.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
  }

  /// Suelta la referencia al rostro cuando cambia la presentación.
  @override
  void dispose() {
    _coordinator._anchors.remove(this);
    super.dispose();
  }

  /// Deja el espacio de llegada intacto aunque el overlay pinte al personaje.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _coordinator.hidden,
    child: widget.child,
    builder: (context, hidden, child) => Opacity(
      opacity: hidden ? 0 : 1,
      child: TickerMode(enabled: !hidden, child: child!),
    ),
  );
}
