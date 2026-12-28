// browser_music_catalog.part.dart — Catálogo profesional de beats, rap, flows y trap para `musicaTE`.
//
// QUÉ HACE:
// Define la familia principal de rap, freestyle, boom bap, drill, detroit, pluggnb, rage, phonk,
// west coast y trap, y la combina con `_musicUrbanMelodicCatalog` preservando prioridad de compuestos.
//
// POR QUÉ EXISTE:
// Separa el conocimiento acústico en partes cohesivas < 199 líneas (SRP).

part of 'browser_music_discovery.dart';

typedef _MusicGenreEntry = ({
  String tag,
  String label,
  List<String> keywords,
  List<String> neighbors,
  List<String> queries,
});

const List<_MusicGenreEntry> _musicRapBeatCatalog = [
  (
    tag: 'rap_improvisacion',
    label: 'Rap para Improvisar / Freestyle & Batalla',
    keywords: ['improvisar', 'improvisacion', 'inprovisacion', 'rapear', 'para rapear', 'para improvisar', 'batalla de gallos', 'fms', 'minuto libre', 'base para rapear'],
    neighbors: ['boombap', 'rapflow', 'conciencia_beat', 'trap', 'westcoast'],
    queries: [
      'base de rap para improvisar rapear 90 bpm instrumental',
      'instrumental rap beat para improvisacion freestyle 2026',
      'pista de rap para rapear estilo fms batalla de gallos',
      'hard freestyle rap beat para improvisar doble tempo',
    ],
  ),
  (
    tag: 'boombap',
    label: 'Boom Bap / Freestyle 90 BPM',
    keywords: ['boom bap', 'boombap', 'bombo y caja', 'freestyle', 'cypher', 'underground'],
    neighbors: ['rapflow', 'westcoast', 'lofi', 'piano'],
    queries: [
      'old school boom bap 90 bpm freestyle beat instrumental',
      'bombo y caja base de rap underground profesional',
      'hard 90s boom bap cypher type beat instrumental',
      'jazz boom bap sample freestyle pista rap',
    ],
  ),
  (
    tag: 'rapflow',
    label: 'Rap Flow / Base Profesional',
    keywords: ['rap flow', 'base de rap', 'base rap', 'doble tempo', 'bars', 'hip hop', 'hiphop'],
    neighbors: ['boombap', 'westcoast', 'trap', 'drill'],
    queries: [
      'hard rap flow freestyle type beat instrumental pro',
      'base de rap profesional flow oscuro 92 bpm',
      'hip hop aggressive freestyle rap instrumental',
      'latino rap cypher flow beat instrumental',
    ],
  ),
  (
    tag: 'plugg',
    label: 'Pluggnb / Melodic Cloud Beat',
    keywords: ['pluggnb', 'plugg', 'cloud rap'],
    neighbors: ['rage', 'rnb', 'trap', 'synth'],
    queries: [
      'dreamy pluggnb melodic type beat instrumental',
      'smooth pluggnb rnb flow beat studio',
      'ambient cloud rap pluggnb type beat pro',
    ],
  ),
  (
    tag: 'detroit',
    label: 'Detroit / Flint Hard Beat',
    keywords: ['detroit', 'ditroit', 'flint', 'michigan', 'detroit flow', 'yn jay', 'rio da yung'],
    neighbors: ['drill', 'trap', 'rapflow', 'westcoast'],
    queries: [
      'hard detroit flint type beat instrumental 2026',
      'uptempo detroit michigan piano 808 flow beat',
      'detroit trap latino freestyle beat instrumental',
      'aggressive michigan detroit 808 rap beat pro',
    ],
  ),
  (
    tag: 'drill',
    label: 'UK / NY / Latino Drill Instrumental',
    keywords: ['uk drill', 'ny drill', 'brooklyn drill', 'sample drill', 'drill latino', 'jersey drill', 'drill', 'dril'],
    neighbors: ['detroit', 'trap', 'rapflow', 'phonk', 'uk_garage'],
    queries: [
      'melodic sample drill type beat instrumental 2026',
      'hard uk ny drill 808 slide beat pro',
      'drill latino oscuro freestyle flow instrumental 142 bpm',
      'jersey brooklyn drill bounce type beat instrumental',
    ],
  ),
  (
    tag: 'rage',
    label: 'Rage / Hyper-Synth Trap Beat',
    keywords: ['rage beat', 'rage trap', 'hyperpop', 'opium'],
    neighbors: ['plugg', 'synth', 'trap', 'phonk'],
    queries: [
      'futuristic rage synth trap type beat pro',
      'dark rage opium guitar beat instrumental',
      'hard hyper-synth rage flow type beat',
    ],
  ),
  (
    tag: 'phonk',
    label: 'Drift / Brazilian Phonk Mix',
    keywords: ['phonk', 'funk automotivo', 'montagem'],
    neighbors: ['rage', 'house', 'detroit', 'dembow'],
    queries: [
      'dark drift phonk cowbell mix instrumental',
      'brazilian phonk bass boosted beat pro',
      'aggressive memphis phonk rap beat',
    ],
  ),
  (
    tag: 'westcoast',
    label: 'West Coast / G-Funk Groove',
    keywords: ['west coast', 'westcoast', 'g-funk', 'g funk'],
    neighbors: ['boombap', 'rapflow', 'detroit', 'rnb'],
    queries: [
      'west coast g funk synth type beat instrumental',
      'classic LA bounce hip hop flow beat pro',
      'west coast gangsta rap freestyle pista 95 bpm',
    ],
  ),
  (
    tag: 'conciencia_beat',
    label: 'Rap Conciencia / Storytelling Beat',
    keywords: ['conciencia', 'rap conciencia', 'reflexivo', 'storytelling', 'conscious rap', 'profundo', 'inspirador'],
    neighbors: ['boombap', 'rapflow', 'piano', 'lofi', 'rnb'],
    queries: [
      'rap conciencia reflexivo beat instrumental 2026',
      'conscious storytelling boom bap soul beat instrumental',
      'base de rap conciencia piano guitarra 90 bpm',
      'deep conscious hip hop freestyle type beat pro',
    ],
  ),
];

const _MusicGenreEntry _musicTrapFallback = (
  tag: 'trap',
  label: 'Dark Melodic Trap Studio',
  keywords: ['trap', '808', 'type beat', 'rap'],
  neighbors: ['detroit', 'drill', 'plugg', 'rapflow', 'reggaeton'],
  queries: [
    'dark melodic trap type beat studio instrumental',
    'hard 808 flute trap flow beat instrumental',
    'trap latino oscuro freestyle pista 140 bpm',
    'aggressive dark trap 808 type beat pro',
  ],
);

/// Catálogo unificado ordenado de subgéneros específicos a generales (`trap` al final).
/// El tropical va primero: sus claves compuestas ("dembow freestyle") no deben caer en rap.
const List<_MusicGenreEntry> _musicDiscoveryCatalog = [
  ..._musicTropicalBeatCatalog,
  ..._musicWorldBeatCatalog,
  ..._musicRapBeatCatalog,
  ..._musicUrbanMelodicCatalog,
  ..._musicGlobalCatalog,
  _musicTrapFallback,
];
