// browser_devtools_storage_view.dart — Inspector de Aplicación: Cookies Nativas, Storage y SW.
// QUÉ HACE: Muestra las cookies reales del motor nativo (`CookieManager`, incluyendo `HttpOnly`,
//   `Secure` y `SameSite`), entradas de `localStorage`/`sessionStorage`, Service Workers y CacheStorage.
// CÓMO FUNCIONA: Recibe [BrowserServiceSnapshot] capturado en vivo y permite eliminar cookies
//   individuales de forma real sin afectar las sesiones vinculadas de otros orígenes.
// POR QUÉ EXISTE: Separa la pestaña Application del contenedor DevTools por SRP (< 199 líneas).
library;

import 'package:flutter/material.dart';
import '../../domain/browser_service_snapshot.dart';

/// Vista de almacenamiento web real (Cookies HttpOnly, Storage y Service Workers).
class BrowserDevToolsStorageView extends StatelessWidget {
  const BrowserDevToolsStorageView({
    super.key,
    required this.snapshot,
    required this.onDeleteCookie,
  });

  final BrowserServiceSnapshot? snapshot;
  final ValueChanged<BrowserCookieEntry> onDeleteCookie;

  /// Renderiza las secciones de almacenamiento con tipografía profesional `Inter` + `JetBrainsMono`.
  @override
  Widget build(BuildContext context) {
    final nativeCookies = snapshot?.nativeCookies ?? const <BrowserCookieEntry>[];
    final ls = snapshot?.localStorage ?? const <String, String>{};
    final ss = snapshot?.sessionStorage ?? const <String, String>{};
    final sw = snapshot?.serviceWorkers ?? const <String>[];
    final caches = snapshot?.cacheNames ?? const <String>[];
    const mono = TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11);

    return ListView(
      children: [
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          title: Text(
            'Cookies Nativas (${nativeCookies.length} · incluye HttpOnly y Secure)',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (nativeCookies.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              '(Sin cookies registradas para este origen)',
              style: mono,
            ),
          ),
        for (final c in nativeCookies)
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            title: Text(
              '${c.name} (${c.domain}${c.path})'
              '${c.isHttpOnly ? " · HttpOnly" : ""}'
              '${c.isSecure ? " · Secure" : ""}'
              '${c.sameSite.isNotEmpty ? " · ${c.sameSite}" : ""}',
              style: mono.copyWith(fontWeight: FontWeight.w700),
            ),
            subtitle: SelectableText(c.value, style: mono),
            trailing: IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline_rounded, size: 16),
              onPressed: () => onDeleteCookie(c),
            ),
          ),
        const Divider(height: 12),
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          title: Text(
            'localStorage (${ls.length}) · sessionStorage (${ss.length})',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final e in [...ls.entries, ...ss.entries])
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            title: Text(e.key, style: mono.copyWith(fontWeight: FontWeight.w600)),
            subtitle: SelectableText(e.value, style: mono),
          ),
        const Divider(height: 12),
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          title: Text(
            'Service Workers (${sw.length}) · CacheStorage (${caches.length})',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: SelectableText(
            sw.isEmpty && caches.isEmpty
                ? '(Sin Service Workers ni cachés activas en este origen)'
                : [...sw, for (final k in caches) '[cache] $k'].join('\n'),
            style: mono,
          ),
        ),
      ],
    );
  }
}
