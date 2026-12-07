// nano_flow_signature.dart — Huella estructural, anclas y controles seguros sobre [NanoSnapshot].
//
// QUÉ HACE:
// Calcula la firma determinista de cada pantalla, selecciona un texto ancla estable
// para `waitForVisible` y extrae controles accionables seguros resolviendo filas clicables.
//
// CÓMO FUNCIONA:
// Filtra únicamente nodos de la ventana de aplicación (`windowType == 1` y mismo paquete,
// excluyendo relojes y `com.android.systemui`), resuelve el ancestro clicable mediante
// `snap.tapTargetFor(node)` y bloquea etiquetas destructivas.
//
// POR QUÉ EXISTE:
// Separa la heurística de percepción del modelo puro en `nano_flow_graph.dart` (< 140 líneas).
library;

import '../perception/nano_snapshot.dart';
import 'nano_flow_graph.dart';

/// Utilidades puras para identificar pantallas y filtrar acciones riesgosas.
abstract final class NanoFlowSignature {
  static final RegExp _clockPattern = RegExp(
    r'^\d{1,2}:\d{2}(?:\s?[ap]\.?\s?m\.?)?$',
    caseSensitive: false,
  );

  static const List<String> _riskyKeywords = [
    'eliminar', 'borrar', 'delete', 'remove', 'cerrar sesión', 'cerrar sesion',
    'logout', 'log out', 'sign out', 'salir de la cuenta', 'desinstalar',
    'uninstall', 'pagar', 'pay', 'comprar', 'buy', 'transferir', 'transfer',
    'restablecer', 'reset', 'formatear', 'enviar', 'send',
    'iniciar sesión', 'iniciar sesion', 'sign in', 'log in',
    'modo avión', 'modo avion', 'airplane',
  ];

  static const Set<String> _genericShortIds = {
    'title', 'summary', 'label', 'text', 'text1', 'text2', 'name',
    'icon', 'icon_frame', 'container', 'content', 'root', 'app_bar_layout',
  };

  static const Set<String> _passiveStateLabels = {
    'activado', 'desactivado', 'conectado', 'desconectado',
    'enabled', 'disabled', 'connected', 'disconnected', 'on', 'off',
    'desplazarse hacia arriba', 'navigate up',
  };

  /// Indica paquetes ajenos a la app objetivo que no deben registrarse como pantallas del flujo.
  static bool isDisallowedForeignPackage(String pkg, String nanoPkg) {
    final p = pkg.trim().toLowerCase();
    if (p.isEmpty || p == nanoPkg.toLowerCase()) return true;
    if (p == 'com.android.systemui' || p.contains('launcher')) return true;
    if (p == 'com.oplus.account' || p.contains('account') || p.contains('login')) return true;
    return false;
  }

  /// Devuelve `true` si la etiqueta sugiere una acción destructiva o irreversible.
  static bool isDestructiveLabel(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return false;
    return _riskyKeywords.any(lower.contains);
  }

  /// Nodos visibles pertenecientes solo a la ventana principal de [snap.package].
  static Iterable<NanoNode> appNodes(NanoSnapshot snap) => snap.visibleNodes.where(
    (n) =>
        n.windowType == 1 &&
        (n.packageName.isEmpty || n.packageName == snap.package),
  );

  /// Calcula una firma estable combinando encabezado (<=6) y cuerpo (`top >= 420`, <=12)
  /// para detectar cambios reales de pestaña/catálogo aunque la barra superior sea fija.
  static String fromSnapshot(NanoSnapshot snap) {
    final header = <String>[];
    final body = <String>[];
    for (final node in appNodes(snap)) {
      final label = _shortLabel(node);
      final token = (label.isNotEmpty && !_clockPattern.hasMatch(label))
          ? 'txt:$label'
          : (node.id.isNotEmpty ? 'id:${node.id.split('/').last}' : '');
      if (token.isEmpty) continue;
      if (node.bounds.top >= 420) {
        if (body.length < 12) body.add(token);
      } else if (header.length < 6) {
        header.add(token);
      }
      if (header.length >= 6 && body.length >= 12) break;
    }
    return '${snap.package}|${header.join(';')}|${body.join(';')}';
  }

  static final RegExp _volatilePromoPattern = RegExp(
    r'(env[ií]o gratis|descuento|\bsale\b|\bcop\b|\busd\b|\$|vendidos|\bmoq\b|\d+%)',
    caseSensitive: false,
  );

  /// Devuelve un texto corto estable priorizando el cuerpo (`top >= 420`) y excluyendo banners volátiles.
  static String anchorText(NanoSnapshot snap) {
    String? headerFallback;
    for (final node in appNodes(snap)) {
      final candidate = node.text.trim().isNotEmpty
          ? node.text.trim()
          : node.description.trim();
      if (candidate.length >= 3 &&
          candidate.length <= 42 &&
          !_clockPattern.hasMatch(candidate) &&
          !_volatilePromoPattern.hasMatch(candidate)) {
        if (node.bounds.top >= 420) return candidate;
        headerFallback ??= candidate;
      }
    }
    return headerFallback ?? '';
  }

  /// Extrae controles accionables con etiqueta legible resolviendo el ancestro clicable.
  static List<NanoFlowControl> safeControls(NanoSnapshot snap) {
    final nodes = appNodes(snap).toList(growable: false);
    final idCounts = <String, int>{};
    final blockedBounds = <String>{};
    for (final n in nodes) {
      if (n.id.isNotEmpty) idCounts[n.id] = (idCounts[n.id] ?? 0) + 1;
      final lbl = _shortLabel(n);
      if (isDestructiveLabel(lbl) || isDestructiveLabel(n.id)) {
        final b = snap.tapTargetFor(n).bounds;
        blockedBounds.add('${b.left},${b.top},${b.right},${b.bottom}');
      }
    }

    final out = <NanoFlowControl>[];
    final seen = <String>{};
    final seenTargetBounds = <String>{};
    for (final node in nodes) {
      final editable = node.editable || node.supportsSetText;
      final tapTarget = snap.tapTargetFor(node);
      if (!tapTarget.clickable && !editable) continue;
      final b = tapTarget.bounds;
      if (b.width <= 0 || b.height <= 0) continue;
      final boundsKey = '${b.left},${b.top},${b.right},${b.bottom}';
      if (blockedBounds.contains(boundsKey) || !seenTargetBounds.add(boundsKey)) continue;

      final label = _shortLabel(node);
      if (label.isEmpty || _clockPattern.hasMatch(label)) continue;
      if (_passiveStateLabels.contains(label.toLowerCase())) continue;
      if (isDestructiveLabel(label) || isDestructiveLabel(node.id)) continue;

      final shortId = node.id.split('/').last.split(':').last.toLowerCase();
      final uniqueId =
          node.id.isNotEmpty &&
          (idCounts[node.id] ?? 0) == 1 &&
          !_genericShortIds.contains(shortId);

      final key = '${label.toLowerCase()}|${uniqueId ? node.id : ''}';
      if (!seen.add(key)) continue;

      out.add(
        NanoFlowControl(
          key: key,
          id: node.id,
          label: label,
          editable: editable,
          preferId: uniqueId,
        ),
      );
    }
    return out;
  }

  static String _shortLabel(NanoNode node) {
    final t = node.text.trim();
    if (t.isNotEmpty) return t.length <= 96 ? t : t.substring(0, 96);
    final d = node.description.trim();
    if (d.isNotEmpty) return d.length <= 96 ? d : d.substring(0, 96);
    final h = node.hint.trim();
    if (h.isNotEmpty) return h.length <= 96 ? h : h.substring(0, 96);
    return '';
  }
}
