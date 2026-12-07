/// Reconoce los destinos explícitos del texto de auditoría antes de despacharlo.
abstract final class BotScopeTargets {
  static final _urls = RegExp(
    r'''https?://[^\s"'\);,]+''',
    caseSensitive: false,
  );
  static final _names = RegExp(
    r'\b[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)+\b',
    caseSensitive: false,
  );

  /// Convierte un destino introducido por el dueño o una URL en su host canónico.
  static String normalize(String raw) {
    final value = raw.trim().toLowerCase();
    if (value.isEmpty) return '';
    final uri = Uri.tryParse(value.contains('://') ? value : 'https://$value');
    return (uri?.host ?? '').replaceFirst(RegExp(r'\.$'), '');
  }

  /// Enumera los hosts de las URL y nombres explícitos restantes sin tratar la
  /// ruta de una URL como otro dominio. La lista conserva el orden de hallazgo.
  static Set<String> collect(String input) {
    final targets = <String>{};
    if (input.contains('ip route') && input.contains('nmap')) {
      targets.add('lan-gateway');
    }
    final rest = input.replaceAllMapped(_urls, (m) {
      final host = normalize(m.group(0)!);
      if (host.isNotEmpty) targets.add(host);
      return ' ';
    });
    for (final match in _names.allMatches(rest)) {
      targets.add(match.group(0)!.toLowerCase());
    }
    return targets;
  }
}
