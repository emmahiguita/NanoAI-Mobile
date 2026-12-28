// browser_music_catalog_urban.part.dart — Catálogo urbano, melódico y electrónico para `musicaTE`.
//
// QUÉ HACE:
// Agrupa los estilos urbanos, melódicos y atmosféricos (afrotrap, reggaetón, dembow, corridos,
// R&B, house, synthwave, lo-fi y piano) con sus vecindades acústicas y búsquedas profesionales.
//
// POR QUÉ EXISTE:
// Mantiene el catálogo musical modular por familia sonora y estrictamente bajo 199 líneas (SRP).

part of 'browser_music_discovery.dart';

const List<_MusicGenreEntry> _musicUrbanMelodicCatalog = [
  (
    tag: 'afro',
    label: 'Afrotrap / Afrobeats Session',
    keywords: ['afrotrap', 'afrobeats', 'afrobeat', 'amapiano', 'afro'],
    neighbors: ['tropical_flow', 'dancehall', 'champeta', 'dembow'],
    queries: [
      'afrotrap afrobeats type beat instrumental pro',
      'amapiano afrobeat chill bounce beat studio',
      'afro swing melodic flow instrumental beat',
    ],
  ),
  (
    tag: 'dembow',
    label: 'Dembow / Perreo Club Beat',
    keywords: ['dembow', 'guaracha', 'alofoke'],
    neighbors: ['reggaeton', 'dancehall', 'moombahton', 'afro'],
    queries: [
      'dembow dominicano instrumental pista club',
      'hard dembow perreo flow type beat pro',
      'fast dembow urbano freestyle instrumental',
    ],
  ),
  (
    tag: 'reggaeton',
    label: 'Reggaetón / Urbano Melódico',
    keywords: ['reggaeton', 'reggaetón', 'perreo', 'feid', 'mora', 'bad bunny'],
    neighbors: ['dembow', 'tropical_flow', 'dancehall', 'bachata_beat'],
    queries: [
      'reggaeton dark perreo type beat instrumental',
      'melodic reggaeton synth flow beat studio',
      'reggaeton comercial profesional pista 94 bpm',
    ],
  ),
  (
    tag: 'corridos',
    label: 'Corridos Tumbados / Requinto',
    keywords: ['corridos', 'tumbados', 'requinto', 'sierreño', 'belico', 'bélico'],
    neighbors: ['trap', 'reggaeton', 'westcoast', 'piano'],
    queries: [
      'corridos tumbados requinto instrumental beat',
      'belico sierreño guitarra trap instrumental',
      'corrido tumbado flow pista profesional',
    ],
  ),
  (
    tag: 'lofi',
    label: 'Lo-Fi Chill / Jazz Hop',
    keywords: ['lofi', 'lo-fi', 'chillhop', 'study beats'],
    neighbors: ['rnb', 'piano', 'boombap', 'synth'],
    queries: [
      'chill lofi jazz hip hop beats instrumental',
      'late night lofi vinyl boom bap beat mix',
      'smooth jazzhop freestyle study instrumental',
    ],
  ),
  (
    tag: 'rnb',
    label: 'R&B Soul / Late Night Vibes',
    keywords: ['r&b', 'rnb', 'neo soul', 'soul'],
    neighbors: ['afro', 'lofi', 'plugg', 'reggaeton'],
    queries: [
      'smooth late night rnb soul type beat instrumental',
      'melodic guitar rnb trapsoul beat studio',
      'neo soul chill flow instrumental beat pro',
    ],
  ),
  (
    tag: 'house',
    label: 'Deep / Tech House Groove',
    keywords: ['tech house', 'deep house', 'afro house', 'techno', 'house'],
    neighbors: ['synth', 'afro', 'phonk', 'dembow'],
    queries: [
      'groovy afro deep house instrumental mix',
      'melodic tech house instrumental beat session pro',
      'underground house bassline groove mix',
    ],
  ),
  (
    tag: 'synth',
    label: 'Synthwave / Dark Electronic',
    keywords: ['synthwave', 'cyberpunk', 'retrowave', 'darkwave'],
    neighbors: ['house', 'rage', 'lofi', 'plugg'],
    queries: [
      'dark synthwave cyberpunk outrun instrumental',
      'analog synth electronic beat mix pro',
      'retrowave night drive synth instrumental',
    ],
  ),
  (
    tag: 'piano',
    label: 'Emotional Piano / Acoustic Beat',
    keywords: ['piano', 'emotional', 'acústico', 'acoustic', 'guitar beat'],
    neighbors: ['rnb', 'lofi', 'boombap', 'rapflow'],
    queries: [
      'emotional piano guitar rap beat instrumental',
      'cinematic melodic hip hop freestyle pista',
      'sad piano rap flow type beat pro',
    ],
  ),
];
