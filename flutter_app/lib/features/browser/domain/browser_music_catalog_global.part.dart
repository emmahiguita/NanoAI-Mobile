// browser_music_catalog_global.part.dart — Catálogo global multigénero para descubrimiento variado.
//
// QUÉ HACE:
// Amplía `musicaTE` más allá de beats urbanos incorporando Rock/Alternativo, Indie/Dream Pop,
// Salsa/Tropical, Bachata, Cumbia/Regional, Pop/Synth-Pop, Jazz/Funk, Techno/Melodic y Metal/Clásica,
// con consultas enfocadas en canciones completas, sesiones en vivo y joyas poco repetidas.
//
// CÓMO FUNCIONA:
// Se integra como `part` de `browser_music_discovery.dart` respetando fronteras de palabra y
// grafos de vecindad acústica (`neighbors`) para transiciones coherentes con el gusto del oyente.
//
// POR QUÉ EXISTE:
// Evita sesgar el explorador a un único género cuando el usuario escucha rock, pop, salsa o electrónica (< 199 líneas).

part of 'browser_music_discovery.dart';

const List<_MusicGenreEntry> _musicGlobalCatalog = [
  (
    tag: 'rock_alt',
    label: 'Rock Alternativo & Clásicos ocultos',
    keywords: ['rock', 'alternativo', 'grunge', 'cerati', 'soda', 'arctic', 'strokes', 'indie rock'],
    neighbors: ['indie_pop', 'metal_hard', 'pop_synth', 'jazz_funk'],
    queries: [
      'rock alternativo en español joyas ocultas canciones',
      'alternative indie rock deep cuts session live',
      'post punk modern rock canciones poco conocidas mix',
      'classic rock hidden album tracks high quality',
    ],
  ),
  (
    tag: 'indie_pop',
    label: 'Indie / Dream Pop & Bedroom Session',
    keywords: ['indie', 'dream pop', 'shoegaze', 'tame impala', 'mac demarco', 'bedroom pop'],
    neighbors: ['rock_alt', 'pop_synth', 'synth', 'rnb'],
    queries: [
      'indie dream pop hidden gems playlist canciones',
      'indie alternativo latino artistas emergentes session',
      'psychedelic indie groove deep cuts mix',
    ],
  ),
  (
    tag: 'pop_synth',
    label: 'Pop Moderno / Nu-Disco & Funk Pop',
    keywords: ['pop', 'nu disco', 'disco', 'funk pop', 'dua', 'weeknd', 'daft'],
    neighbors: ['indie_pop', 'synth', 'rnb', 'house'],
    queries: [
      'nu disco synth pop groovy hidden tracks mix',
      'modern pop r&b deep cuts underrated songs',
      'electro funk pop live session canciones variadas',
    ],
  ),
  (
    tag: 'salsa_tropical',
    label: 'Salsa Brava / Romántica & Guaguancó',
    keywords: ['salsa', 'guaguanco', 'timba', 'son cubano', 'lavoe', 'ruben blades', 'marc anthony'],
    neighbors: ['bachata_merengue', 'cumbia_latina', 'jazz_funk', 'afro'],
    queries: [
      'salsa brava clasica joyas de coleccion orquesta',
      'salsa romantica y descarga cubana temas variados',
      'latin jazz salsa guaguanco vinilo clasicos',
    ],
  ),
  (
    tag: 'bachata_merengue',
    label: 'Bachata Sensual /Dominicana & Merengue',
    keywords: ['bachata', 'merengue', 'aventura', 'romeo santos', 'juan luis guerra'],
    neighbors: ['salsa_tropical', 'reggaeton', 'cumbia_latina', 'rnb'],
    queries: [
      'bachata dominicana guitarra clasica y moderna mix',
      'merengue clasico y moderno orquesta pistas variadas',
      'bachata acustica en vivo canciones poco repetidas',
    ],
  ),
  (
    tag: 'cumbia_latina',
    label: 'Cumbia / Vallenato & Tropical Psicodélica',
    keywords: ['cumbia', 'vallenato', 'chicha', 'sonidera', 'tropical'],
    neighbors: ['salsa_tropical', 'bachata_merengue', 'corridos', 'afro'],
    queries: [
      'cumbia clasica y psicodelica latinoamericana joyas',
      'vallenato clasico acordeon canciones inolvidables',
      'electro cumbia fusion alternativa sesion variada',
    ],
  ),
  (
    tag: 'jazz_funk',
    label: 'Jazz Fusion / Neo-Funk & Groove',
    keywords: ['jazz', 'blues', 'funk', 'fusion', 'bossa', 'saxophone'],
    neighbors: ['rnb', 'lofi', 'piano', 'salsa_tropical'],
    queries: [
      'japanese jazz fusion city pop groove hidden gems',
      'modern funk soul live studio session band',
      'bossa nova cool jazz quartet canciones variadas',
    ],
  ),
  (
    tag: 'techno_melodic',
    label: 'Melodic Techno / Progressive & DnB',
    keywords: ['melodic techno', 'progressive house', 'drum and bass', 'dnb', 'trance', 'boiler room'],
    neighbors: ['house', 'synth', 'phonk', 'indie_pop'],
    queries: [
      'melodic techno progressive underground live set tracks',
      'liquid drum and bass atmospheric vocal mix',
      'organic house melodic electronic deep tracks',
    ],
  ),
  (
    tag: 'metal_hard',
    label: 'Metal / Hard Rock & Prog',
    keywords: ['metal', 'heavy metal', 'metalcore', 'hard rock', 'prog', 'metallica', 'deftones'],
    neighbors: ['rock_alt', 'synth', 'rage', 'soundtrack_epic'],
    queries: [
      'progressive alt metal underrated songs deep cuts',
      'hard rock heavy riffs hidden gems full tracks',
      'melodic metalcore post hardcore variadas canciones',
    ],
  ),
  (
    tag: 'soundtrack_epic',
    label: 'Bandas Sonoras / Orquestal & Neo-Clásica',
    keywords: ['soundtrack', 'ost', 'hans zimmer', 'orchestral', 'clasica', 'neoclassical', 'violin'],
    neighbors: ['piano', 'synth', 'jazz_funk', 'rock_alt'],
    queries: [
      'neoclassical piano strings cinematic hidden masterpieces',
      'epic soundtrack ost underrated themes lossless',
      'modern classical ambient instrumental composition',
    ],
  ),
];
