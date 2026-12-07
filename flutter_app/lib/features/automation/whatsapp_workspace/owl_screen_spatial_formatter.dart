import '../../automation/engine/perception/nano_snapshot.dart';

/// Convierte un [NanoSnapshot] en un mapa espacial semántico legible para LLMs.
///
/// QUÉ HACE: agrupa nodos visibles por zona vertical (superior, contenido, inferior),
/// anota roles reales (`[Botón]`, `[Campo]`, `[Interruptor: ON/OFF]`, `[Encabezado]`) y
/// señala alineación `[Izq]`/`[Der]` en contenido para distinguir emisor/receptor en chats.
/// CÓMO FUNCIONA: deduce dimensiones de pantalla desde los `bounds` observados, ordena
/// de arriba hacia abajo / izquierda a derecha y filtra contraseñas sin borrar duplicados útiles.
/// POR QUÉ EXISTE: reemplaza el texto plano sin contexto por comprensión estructural real
/// con 0 MB extra de RAM y 0 dependencias externas.
abstract final class OwlScreenSpatialFormatter {
  static const int _maxNodesPerReport = 90;

  static String format(NanoSnapshot hierarchy) {
    final visible = hierarchy.visibleNodes
        .where((n) => !n.password && _hasSignal(n))
        .toList(growable: false);
    if (visible.isEmpty) return '(sin nodos accesibles visibles)';

    var maxW = 1080;
    var maxH = 1920;
    for (final n in visible) {
      if (n.bounds.right > maxW) maxW = n.bounds.right;
      if (n.bounds.bottom > maxH) maxH = n.bounds.bottom;
    }

    final sorted = List<NanoNode>.from(visible)
      ..sort((a, b) {
        final dy = a.bounds.top - b.bounds.top;
        return dy.abs() > 14 ? dy : a.bounds.left - b.bounds.left;
      });

    final top = <String>[];
    final body = <String>[];
    final bottom = <String>[];
    final seen = <String>{};
    var count = 0;

    for (final n in sorted) {
      if (count >= _maxNodesPerReport) break;
      final label = _cleanLabel(n);
      if (label.isEmpty) continue;

      final cy = (n.bounds.top + n.bounds.bottom) / 2.0;
      final zone = cy < maxH * 0.14
          ? 0
          : (cy > maxH * 0.86 ? 2 : 1);
      final role = _roleTag(n);
      final align = zone == 1 ? _alignTag(n, maxW) : '';
      final line = '$role$align$label';

      // Evita duplicados idénticos en la misma posición aproximada, pero conserva
      // elementos repetidos en posiciones distintas (ej. precios o botones "Agregar").
      final dedupKey = '$zone|$line|${n.bounds.top ~/ 24}|${n.bounds.left ~/ 48}';
      if (!seen.add(dedupKey)) continue;

      if (zone == 0) {
        top.add(line);
      } else if (zone == 2) {
        bottom.add(line);
      } else {
        body.add(line);
      }
      count++;
    }

    final out = StringBuffer();
    if (top.isNotEmpty) {
      out.writeln('[Barra superior]');
      for (final l in top) {
        out.writeln('- $l');
      }
    }
    if (body.isNotEmpty) {
      out.writeln('[Contenido]');
      for (final l in body) {
        out.writeln('- $l');
      }
    }
    if (bottom.isNotEmpty) {
      out.writeln('[Barra inferior]');
      for (final l in bottom) {
        out.writeln('- $l');
      }
    }
    return out.toString().trimRight();
  }

  static bool _hasSignal(NanoNode n) =>
      n.label.isNotEmpty || n.hint.isNotEmpty || n.stateDescription.isNotEmpty;

  static String _cleanLabel(NanoNode n) {
    final base = n.label.isNotEmpty ? n.label : n.hint;
    final clean = base.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= 160) return clean;
    return '${clean.substring(0, 157)}...';
  }

  static String _roleTag(NanoNode n) {
    if (n.editable) {
      final focus = n.focused ? ' enfocado' : '';
      return '[Campo$focus] ';
    }
    if (n.checkable) return '[Interruptor:${n.checked ? 'ON' : 'OFF'}] ';
    if (n.heading) return '[Título] ';
    if (n.selected) return '[Seleccionado] ';
    if (n.clickable) return '[Botón] ';
    return '';
  }

  static String _alignTag(NanoNode n, int screenW) {
    if (screenW <= 0 || n.bounds.width <= 0) return '';
    final widthRatio = n.bounds.width / screenW;
    if (widthRatio >= 0.78) return '';
    if (n.bounds.left > screenW * 0.26 && n.bounds.right > screenW * 0.72) {
      return '[Der] ';
    }
    if (n.bounds.left < screenW * 0.22 && n.bounds.right < screenW * 0.78) {
      return '[Izq] ';
    }
    return '';
  }
}
