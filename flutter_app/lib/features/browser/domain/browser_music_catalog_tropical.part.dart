// browser_music_catalog_tropical.part.dart — Catálogo dedicado de beats tropicales, caribeños y flows.
//
// QUÉ HACE:
// Agrupa los instrumentales y beats de la familia tropical/caribeña (dancehall, riddim, reggae/dub,
// moombahton, champeta, salsa/timba, bachata/merengue y cumbia/vallenato urbanos) con vecindades
// acústicas entre sí y hacia dembow, reggaetón y afro.
//
// CÓMO FUNCIONA:
// `_tropicalFamilyTags` marca qué etiquetas forman la familia (incluye las versiones vocales del
// catálogo global) para que `_resolveCatalogPool` les reserve una cuota propia de aparición.
// Las palabras clave se escriben sin tildes porque la detección normaliza diacríticos.
//
// POR QUÉ EXISTE:
// Antes estos estilos solo existían como canciones vocales y quedaban fuera del modo Beats (< 199 líneas).

part of 'browser_music_discovery.dart';

/// Etiquetas de la familia tropical/caribeña que reciben cuota reservada en el pool.
const Set<String> _tropicalFamilyTags = <String>{
  'dancehall', 'tropical_flow', 'bomba_plena', 'mambo_merengue', 'reggae_dub',
  'moombahton', 'champeta', 'salsa_beat', 'bachata_beat', 'cumbia_beat',
  'baile_funk', 'happy_upbeat', 'dembow', 'reggaeton', 'afro',
  'salsa_tropical', 'bachata_merengue', 'cumbia_latina', 'urbano_caribe_songs',
};

const List<_MusicGenreEntry> _musicTropicalBeatCatalog = [
  (
    tag: 'dancehall',
    label: 'Dancehall / Riddim & Soca Caribe',
    keywords: ['dancehall', 'riddim', 'bashment', 'soca', 'calypso', 'bouyon', 'jamaican', 'jamaica'],
    neighbors: ['reggae_dub', 'dembow', 'afro', 'moombahton'],
    queries: [
      'dancehall riddim instrumental 2026',
      'jamaican dancehall type beat instrumental',
      'soca bouyon caribbean riddim instrumental',
      'base de dancehall caribeño instrumental',
    ],
  ),
  (
    tag: 'tropical_flow',
    label: 'Tropical Flow / Afro-Caribe & Zouk',
    keywords: ['afro caribe', 'afrocaribe', 'tropical flow', 'tropical beat', 'caribbean beat', 'caribeno', 'zouk', 'kompa', 'konpa'],
    neighbors: ['afro', 'dancehall', 'reggaeton', 'champeta', 'baile_funk'],
    queries: [
      'tropical afro caribbean type beat instrumental',
      'zouk kompa caribbean type beat instrumental',
      'base tropical caribeña flow instrumental',
      'tropical reggaeton afrobeat type beat 2026',
    ],
  ),
  (
    tag: 'reggae_dub',
    label: 'Reggae Roots / Dub Instrumental',
    keywords: ['reggae', 'dub', 'roots reggae', 'ska', 'rocksteady'],
    neighbors: ['dancehall', 'tropical_flow', 'lofi', 'salsa_beat'],
    queries: [
      'roots reggae riddim instrumental',
      'dub reggae bass instrumental beat',
      'reggae flow beat instrumental uso libre',
    ],
  ),
  (
    tag: 'moombahton',
    label: 'Moombahton / Guaracha Tropical',
    keywords: ['moombahton', 'moombah', 'guaracha tropical', 'tribal guarachero'],
    neighbors: ['dembow', 'reggaeton', 'dancehall', 'house'],
    queries: [
      'moombahton tropical instrumental beat',
      'guaracha tropical perreo instrumental',
      'moombahton reggaeton type beat 2026',
    ],
  ),
  (
    tag: 'champeta',
    label: 'Champeta / Afro-Colombiano Beat',
    keywords: ['champeta', 'palenque', 'mapale', 'champeta urbana'],
    neighbors: ['afro', 'tropical_flow', 'cumbia_beat', 'dembow'],
    queries: [
      'champeta urbana instrumental beat',
      'champeta afrobeat type beat instrumental',
      'base de champeta caribe instrumental',
    ],
  ),
  (
    tag: 'salsa_beat',
    label: 'Salsa / Timba Flow Instrumental',
    keywords: ['salsa beat', 'salsa instrumental', 'salsa urbana', 'salsa choke', 'timba', 'montuno'],
    neighbors: ['bachata_beat', 'cumbia_beat', 'tropical_flow', 'reggae_dub'],
    queries: [
      'salsa urbana type beat instrumental',
      'timba cubana montuno instrumental pista',
      'salsa choke beat instrumental',
      'base de salsa con flow instrumental',
    ],
  ),
  (
    tag: 'bachata_beat',
    label: 'Bachata / Bachata Mambo Beat',
    keywords: ['bachata beat', 'bachata instrumental', 'bachata urbana', 'bachata mambo', 'bachata mabo', 'requinto bachata'],
    neighbors: ['mambo_merengue', 'salsa_beat', 'reggaeton', 'dembow', 'happy_upbeat'],
    queries: [
      'bachata mambo flow alegre type beat instrumental 2026',
      'bachata urbana requinto guitar beat instrumental',
      'bachata mambo dominicana pista instrumental',
      'bachata trap fusion instrumental 2026',
    ],
  ),
  (
    tag: 'mambo_merengue',
    label: 'Mambo / Merengue Urbano & De Calle',
    keywords: ['mambo', 'mabo', 'merengue', 'merengue mambo', 'mambo urbano', 'mambo dominicano', 'mambo de calle', 'tambora', 'guira', 'omega'],
    neighbors: ['bachata_beat', 'dembow', 'happy_upbeat', 'salsa_beat', 'bomba_plena'],
    queries: [
      'mambo dominicano merengue urbano beat instrumental 2026',
      'merengue mambo de calle pista instrumental alegre',
      'mambo violento merengue urbano type beat instrumental',
      'merengue tipico tambora guira flow instrumental',
    ],
  ),
  (
    tag: 'cumbia_beat',
    label: 'Cumbia / Vallenato Urbano Beat',
    keywords: ['cumbia beat', 'cumbia instrumental', 'cumbia rap', 'cumbia villera', 'cumbia urbana', 'vallenato beat'],
    neighbors: ['champeta', 'salsa_beat', 'bachata_beat', 'corridos'],
    queries: [
      'cumbia rap type beat instrumental',
      'cumbia urbana beat instrumental pista',
      'cumbia villera base instrumental',
      'vallenato urbano beat instrumental',
    ],
  ),
  (
    tag: 'bomba_plena',
    label: 'Bomba & Plena / Flow Bomba Caribe',
    keywords: ['bomba', 'plena', 'bomba y plena', 'flow bomba', 'percusion caribena', 'boricua'],
    neighbors: ['salsa_beat', 'dancehall', 'dembow', 'tropical_flow'],
    queries: [
      'bomba y plena urbana type beat instrumental 2026',
      'puerto rico bomba flow caribeño beat instrumental',
      'percusion caribeña flow bomba freestyle beat',
    ],
  ),
  (
    tag: 'happy_upbeat',
    label: 'Beat Feliz / Flows Alegres & Verano',
    keywords: ['beat feliz', 'alegre', 'alegria', 'alegres', 'flow alegre', 'flows alegres', 'happy beat', 'feel good', 'upbeat', 'summer beat', 'verano', 'positivo', 'good vibes', 'bailable', 'fiesta', 'sabroso'],
    neighbors: ['mambo_merengue', 'bachata_beat', 'tropical_flow', 'afro', 'reggaeton'],
    queries: [
      'beat feliz alegre verano flow instrumental 2026',
      'instrumental flow alegre tropical caribeño bailable',
      'happy upbeat feel good type beat instrumental 2026',
      'mambo merengue bachata flow alegre pista instrumental',
      'positive good vibes tropical rap beat instrumental',
    ],
  ),
];
