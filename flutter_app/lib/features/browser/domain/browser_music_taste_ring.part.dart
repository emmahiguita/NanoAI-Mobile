// browser_music_taste_ring.part.dart — Sintetizador de consultas de Anillo de Descubrimiento.
//
// QUÉ HACE:
// Construye búsquedas ortogonales en YouTube diferenciando automáticamente entre sesiones de
// **Canciones** (estrenos 2025/2026, artistas similares, joyas ocultas) y **Beats/Instrumentales**
// (type beats 2026, bases freestyle, nuevos productores) sin repetir la pista en curso.
//
// CÓMO FUNCIONA:
// - Filtra tokens presentes en el título actual para no re-buscar el mismo tema.
// - Usa `preferBeats` para elegir ángulos exclusivos de beats o de canciones puras (`EgIQAQ==`).
//
// POR QUÉ EXISTE:
// Separa la generación personalizada por perfil del motor de grafos de géneros (< 199 líneas, SRP).

part of 'browser_music_discovery.dart';

const List<String> _artistDiscoveryAngles = <String>[
  'artistas similares canciones nuevas 2026',
  'estilo parecido tema oficial estreno',
  'hidden gems deep cuts official audio',
  'colaboraciones recientes video oficial',
  'live session acustico estudio oficial',
];

const List<String> _tokenDiscoveryAngles = <String>[
  'estrenos canciones nuevas 2026 oficial',
  'nuevos artistas canciones video oficial',
  'hidden gems deep cuts official audio',
  'temas poco conocidos audio oficial',
  'session en vivo estudio oficial',
];

const List<String> _beatDiscoveryAngles = <String>[
  'type beat 2026 instrumental free',
  'freestyle beat instrumental nuevo 2026',
  'base instrumental profesional 2026',
  'dark melodic type beat prod nuevo',
  'boom bap trap instrumental beat 2026',
];

/// Construye la URL de búsqueda en YouTube respetando host móvil/escritorio y filtro `EgIQAQ==`.
BrowserMusicPick _buildMusicPickUrl({
  required String tag,
  required String label,
  required String query,
  required bool desktopMode,
}) {
  final host = desktopMode ? 'www.youtube.com' : 'm.youtube.com';
  final encoded = Uri.encodeQueryComponent(query);
  return BrowserMusicPick(
    tag: tag,
    label: label,
    query: query,
    url: 'https://$host/results?search_query=$encoded&sp=EgIQAQ%3D%3D',
  );
}

/// Sintetiza una exploración en el anillo de afinidad respetando intención `preferBeats`.
BrowserMusicPick? _buildPersonalizedTastePick({
  required bool hasCatalogMatch,
  required String currentTitle,
  required String currentArtist,
  bool? preferBeats,
  required List<String> learnedTokens,
  required List<String> learnedAuthors,
  required List<String> recentQueries,
  required Random rng,
  required bool desktopMode,
}) {
  final blockedWords = currentTitle
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9áéíóúñ]+'))
      .where((w) => w.length >= 3)
      .toSet();
  final curAuthNorm = currentArtist.trim().toLowerCase();

  final cleanTokens = learnedTokens
      .map((t) => t.trim())
      .where((t) => t.length >= 3 && !blockedWords.contains(t.toLowerCase()))
      .take(6)
      .toList();
  final otherAuthors = learnedAuthors
      .map((a) => a.trim())
      .where((a) => a.length >= 3 && a.toLowerCase() != curAuthNorm)
      .take(5)
      .toList();
  final fallbackAuthors = learnedAuthors
      .map((a) => a.trim())
      .where((a) => a.length >= 3)
      .take(4)
      .toList();

  if (cleanTokens.isEmpty && fallbackAuthors.isEmpty) return null;
  if (hasCatalogMatch && rng.nextDouble() > 0.52) return null;

  for (var attempt = 0; attempt < 4; attempt++) {
    final useAuthorBranch =
        (otherAuthors.isNotEmpty || fallbackAuthors.isNotEmpty) &&
        (cleanTokens.isEmpty || rng.nextBool());
    late final String seed;
    late final String query;
    if (preferBeats == true) {
      final pool = cleanTokens.isNotEmpty ? cleanTokens : fallbackAuthors;
      seed = pool[rng.nextInt(pool.length)];
      final angle = _beatDiscoveryAngles[rng.nextInt(_beatDiscoveryAngles.length)];
      query = '$seed $angle'.trim();
    } else if (useAuthorBranch) {
      final pool = otherAuthors.isNotEmpty ? otherAuthors : fallbackAuthors;
      seed = pool[rng.nextInt(pool.length)];
      final angle = _artistDiscoveryAngles[rng.nextInt(_artistDiscoveryAngles.length)];
      query = '$seed $angle'.trim();
    } else {
      seed = cleanTokens[rng.nextInt(cleanTokens.length)];
      final angle = _tokenDiscoveryAngles[rng.nextInt(_tokenDiscoveryAngles.length)];
      query = '$seed $angle'.trim();
    }
    if (!recentQueries.contains(query)) {
      return _buildMusicPickUrl(
        tag: preferBeats == true ? 'beats_ring' : 'taste_ring',
        label: preferBeats == true ? 'Beats · $seed' : 'Afinidad · $seed',
        query: query,
        desktopMode: desktopMode,
      );
    }
  }
  return null;
}
