// browser_music_catalog_world_beats.part.dart — Catálogo internacional mundial de beats y flows.
//
// QUÉ HACE:
// Cubre escenas globales de instrumentales y beats más allá de Norteamérica/Latam:
// Baile Funk brasileño, UK Garage/Grime/Jersey Club, Afro-Trap/Rai/Oriental (Europa-Magreb-Medio
// Oriente) y Fusión Asiática (K-HipHop, City Pop, Desi/Punjabi Trap).
//
// CÓMO FUNCIONA:
// Se integra en `_musicBeatPoolCatalog` y `_musicDiscoveryCatalog` con palabras clave sin tildes
// y vecindades cruzadas hacia la familia tropical/caribeña y urbana.
//
// POR QUÉ EXISTE:
// Convierte `musicaTE` en un motor de beats realmente mundial sin inflar otros catálogos (< 199 líneas).

part of 'browser_music_discovery.dart';

const List<_MusicGenreEntry> _musicWorldBeatCatalog = [
  (
    tag: 'baile_funk',
    label: 'Baile Funk / Funk Carioca Beat',
    keywords: ['baile funk', 'funk carioca', 'mandelao', 'brazilian funk', 'bossa beat', 'favela'],
    neighbors: ['dembow', 'moombahton', 'phonk', 'tropical_flow'],
    queries: [
      'baile funk carioca type beat instrumental 2026',
      'brazilian funk tropical groove beat instrumental',
      'funk mandelao club type beat instrumental',
      'bossa nova hip hop chill beat instrumental',
    ],
  ),
  (
    tag: 'uk_garage',
    label: 'UK Garage / Grime & Jersey Club',
    keywords: ['uk garage', 'ukg', '2 step', 'grime', 'jersey club', 'baltimore club'],
    neighbors: ['house', 'drill', 'afro', 'dancehall'],
    queries: [
      'uk garage 2 step type beat instrumental 2026',
      'jersey club bounce type beat instrumental',
      'melodic uk garage chill flow beat studio',
      'grime uk instrumental freestyle beat 140 bpm',
    ],
  ),
  (
    tag: 'euro_oriental',
    label: 'Afro-Trap FR / Rai & Oriental Beat',
    keywords: ['afro trap', 'rap francais', 'rai', 'gnawa', 'arabic trap', 'oriental beat', 'habibi', 'oud'],
    neighbors: ['afro', 'tropical_flow', 'drill', 'reggaeton'],
    queries: [
      'french afro trap type beat instrumental 2026',
      'arabic oriental trap oud type beat instrumental',
      'rai urban fusion type beat instrumental',
      'mediterranean afro swing beat instrumental',
    ],
  ),
  (
    tag: 'asian_fusion_beat',
    label: 'K-HipHop / City Pop & Desi Beat',
    keywords: ['k-hiphop', 'khiphop', 'city pop', 'punjabi trap', 'desi', 'bollywood beat', 'shibuya'],
    neighbors: ['rnb', 'plugg', 'lofi', 'trap'],
    queries: [
      'korean rnb k hiphop type beat instrumental 2026',
      'japanese city pop funk type beat instrumental',
      'punjabi desi hip hop type beat instrumental',
      'asian melodic trap flute beat instrumental',
    ],
  ),
];
