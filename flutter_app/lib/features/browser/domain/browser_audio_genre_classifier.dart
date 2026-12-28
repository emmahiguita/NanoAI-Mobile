// browser_audio_genre_classifier.dart
//
// QUÉ HACE:
// Clasifica automáticamente cualquier pista de audio local o descargada en géneros y
// categorías musicales reales (Beats / Instrumentales, Rap / Hip-Hop, Urbano / Reggaetón,
// Electrónica, Rock / Pop, Latina / Tropical, Chill / Clásica o General).
//
// CÓMO FUNCIONA:
// Prioriza el tag `genre` nativo de `MediaStore` / ID3 cuando existe y luego analiza
// título, artista, álbum y nombre de carpeta con patrones deterministas en español e inglés.
//
// POR QUÉ EXISTE:
// Permite separar beats, instrumentales, rap y canciones automáticamente como un
// reproductor musical profesional sin etiquetar archivos a mano (< 85 líneas, SRP).

library;

abstract final class BrowserAudioGenreClassifier {
  static const String beats = 'Beats / Instrumentales';
  static const String rap = 'Rap / Hip-Hop';
  static const String urban = 'Urbano / Reggaetón';
  static const String electronic = 'Electrónica / Phonk';
  static const String rockPop = 'Rock / Pop';
  static const String latin = 'Latina / Tropical';
  static const String chill = 'Chill / Clásica';
  static const String general = 'General';

  static String classify({
    String? rawGenre,
    required String title,
    String? artist,
    String? album,
    String? folder,
  }) {
    final hay = '${rawGenre ?? ""} $title ${artist ?? ""} ${album ?? ""} ${folder ?? ""}'
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');

    bool has(String pattern) => RegExp(pattern).hasMatch(hay);

    // 1. Beats e instrumentales primero (alta prioridad para productores y MCs).
    if (has(
      r'\b(beat|beats|instrumental|instrumentales|type beat|base de rap|'
      r'boom bap|boombap|freestyle|pista|lofi|lo-fi|prod\.|bpm|karaoke|acapella)\b',
    )) {
      return beats;
    }
    if (has(r'\b(rap|hip hop|hip-hop|hiphop|cypher|rapero|underground|drill)\b')) {
      return rap;
    }
    if (has(r'\b(reggaeton|regueton|urbano|perreo|dembow|trap|dancehall|afrobeat)\b')) {
      return urban;
    }
    if (has(r'\b(electronic|electronica|edm|house|techno|dubstep|phonk|synthwave|trance|remix|dj)\b')) {
      return electronic;
    }
    if (has(r'\b(rock|metal|punk|indie|pop|balada|alternativo|grunge)\b')) {
      return rockPop;
    }
    if (has(r'\b(salsa|vallenato|cumbia|bachata|merengue|corrido|ranchera|popular|champeta|norteno)\b')) {
      return latin;
    }
    if (has(r'\b(jazz|blues|clasica|classical|piano|ambient|chill|meditacion|acustico|acoustic)\b')) {
      return chill;
    }
    final cleanGenre = (rawGenre ?? '').trim();
    if (cleanGenre.isNotEmpty &&
        cleanGenre.toLowerCase() != '<unknown>' &&
        cleanGenre.toLowerCase() != 'unknown') {
      return cleanGenre;
    }
    return general;
  }
}
