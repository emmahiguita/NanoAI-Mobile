// browser_music_pool.part.dart — Selección del pool por intención y detección de género sin tildes.
//
// QUÉ HACE:
// - Separa el catálogo por intención: Beats (rap + tropical + urbano + trap) y Temas (global vocal).
// - Reserva una cuota de aparición a la familia tropical/caribeña (`_tropicalFamilyTags`).
// - Detecta el género con frontera de palabra sobre texto normalizado (sin tildes ni ñ).
//
// CÓMO FUNCIONA:
// Con probabilidad `share` restringe el pool a la familia tropical; la cuota sube cuando la pista
// actual ya es tropical para sostener la sesión sin bloquear la exploración del resto.
//
// POR QUÉ EXISTE:
// Antes el modo Beats excluía todo lo urbano/caribeño y el modo Temas recibía consultas de
// instrumentales que luego se descartaban (< 199 líneas, SRP).

part of 'browser_music_discovery.dart';

/// Cuota tropical cuando la pista actual pertenece a la familia tropical/caribeña.
const double _tropicalShareInContext = 0.75;

/// Cuota tropical en modo Beats o automático sin contexto tropical.
const double _tropicalShareBeats = 0.45;

/// Cuota tropical en modo Temas (salsa, bachata, merengue y cumbia vocales).
const double _tropicalShareSongs = 0.25;

/// Beats e instrumentales: todas sus consultas devuelven pistas sin voz.
const List<_MusicGenreEntry> _musicBeatPoolCatalog = [
  ..._musicTropicalBeatCatalog,
  ..._musicWorldBeatCatalog,
  ..._musicRapBeatCatalog,
  ..._musicUrbanMelodicCatalog,
  _musicTrapFallback,
];

final Map<String, RegExp> _musicKeywordRegexCache = <String, RegExp>{};

const Map<String, String> _musicDiacritics = <String, String>{
  'á': 'a', 'à': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i',
  'ï': 'i', 'ó': 'o', 'ò': 'o', 'ö': 'o', 'ú': 'u', 'ù': 'u', 'ü': 'u', 'ñ': 'n',
};

/// Minúsculas sin diacríticos para comparar "caribeño", "guaguancó" o "sierreño" sin fallos.
String _normalizeMusicText(String input) {
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final ch in lower.split('')) {
    out.write(_musicDiacritics[ch] ?? ch);
  }
  return out.toString().trim();
}

/// True si la etiqueta pertenece a la familia tropical/caribeña.
bool _isTropicalTag(String? tag) => tag != null && _tropicalFamilyTags.contains(tag);

/// Elige una consulta fresca de [entry] evitando las ya usadas en [recentQueries].
String _pickFreshQuery(
  _MusicGenreEntry entry,
  List<String> recentQueries,
  Random rng,
) {
  final fresh = entry.queries.where((q) => !recentQueries.contains(q)).toList();
  final pool = fresh.isNotEmpty ? fresh : entry.queries;
  return pool[rng.nextInt(pool.length)];
}

/// Busca una entrada exacta por su `tag` (selector manual de género desde la UI).
_MusicGenreEntry? _findEntryByTag(String? tag) {
  final clean = tag?.trim().toLowerCase() ?? '';
  if (clean.isEmpty) return null;
  for (final entry in _musicDiscoveryCatalog) {
    if (entry.tag == clean) return entry;
  }
  return null;
}

/// Primera entrada del catálogo cuya palabra clave aparece como palabra completa en [text].
///
/// Prioriza el subcatálogo acorde a [preferBeats] (`false` -> canciones vocales, `true` -> beats)
/// para evitar que palabras compartidas (`merengue`, `timba`) clasifiquen una canción como beat.
_MusicGenreEntry? _detectMusicEntry(String text, {bool? preferBeats}) {
  if (text.isEmpty) return null;
  final ordered = preferBeats == false
      ? <_MusicGenreEntry>[..._musicGlobalCatalog, ..._musicBeatPoolCatalog]
      : _musicDiscoveryCatalog;
  for (final entry in ordered) {
    for (final kw in entry.keywords) {
      final regex = _musicKeywordRegexCache.putIfAbsent(
        kw,
        () => RegExp(
          '(?<![a-z0-9])${RegExp.escape(_normalizeMusicText(kw))}(?![a-z0-9])',
        ),
      );
      if (regex.hasMatch(text)) return entry;
    }
  }
  return null;
}

/// Devuelve el pool según intención y aplica la cuota tropical reservada.
///
/// [preferBeats] `true` = Beats, `false` = Temas, `null` = automático (catálogo completo).
/// Si [forceTropical] es `true`, restringe el 100 % del pool a la familia tropical/caribeña.
List<_MusicGenreEntry> _resolveCatalogPool({
  required bool? preferBeats,
  bool forceTropical = false,
  required _MusicGenreEntry? current,
  required Random rng,
}) {
  final base = preferBeats == true
      ? _musicBeatPoolCatalog
      : (preferBeats == false ? _musicGlobalCatalog : _musicDiscoveryCatalog);
  if (forceTropical) {
    final tropical = base.where((e) => _tropicalFamilyTags.contains(e.tag)).toList();
    return tropical.isNotEmpty ? tropical : base;
  }
  final share = _isTropicalTag(current?.tag)
      ? _tropicalShareInContext
      : (preferBeats == false ? _tropicalShareSongs : _tropicalShareBeats);
  if (rng.nextDouble() >= share) return base;
  final tropical = base.where((e) => _tropicalFamilyTags.contains(e.tag)).toList();
  return tropical.isNotEmpty ? tropical : base;
}
