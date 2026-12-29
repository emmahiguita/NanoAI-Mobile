// browser_audio_track.dart — Modelo unificado de pistas reproducibles en Descargas de Nano.
//
// QUÉ HACE:
// Representa descargas verificadas, pistas `MediaStore` (`Music/NanoAI`) y canciones offline
// (0 datos) con `artworkPath` embebido o `videoId` de YouTube para mostrar siempre portadas reales.
//
// CÓMO FUNCIONA:
// Extrae automáticamente `videoId` desde `sourceUrl` en [fromDownload], conserva `artworkPath`
// en [fromMediaStore] y provee filtros/orden y formato de duraciones (`mm:ss`).
//
// POR QUÉ EXISTE:
// Garantiza portadas y metadatos consistentes en toda la playlist y reproductor (< 180L, SRP).
library;

import 'browser_audio_genre_classifier.dart';
import 'browser_download_record.dart';

/// Origen físico de una pista en la biblioteca integrada de Descargas.
enum BrowserAudioTrackSource { downloaded, offlineCache }

/// Modo de repetición de la cola de reproducción integrada.
enum BrowserRepeatMode { off, all, one }

/// Filtro rápido de la pestaña Música en Descargas.
enum BrowserAudioFilter { all, downloaded, offline }

/// Criterio de ordenamiento para la lista de reproducción de Descargas.
enum BrowserAudioSort { recent, titleAsc, largest }

/// Pista inmutable reproducible en [BrowserAudioPlaylistController] vía Media3 nativo.
final class BrowserAudioTrack {
  const BrowserAudioTrack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.source,
    required this.mimeType,
    required this.formatBadge,
    required this.sizeLabel,
    this.artist,
    this.album,
    this.folder = 'Música',
    this.genre = BrowserAudioGenreClassifier.general,
    this.durationMs,
    this.sizeBytes = 0,
    this.addedAtMs = 0,
    this.videoId,
    this.artworkPath,
    this.downloadRecord,
  });

  final String id, title, subtitle, mimeType, formatBadge, sizeLabel, folder, genre;
  final Uri uri;
  final BrowserAudioTrackSource source;
  final String? artist, album, videoId, artworkPath;
  final int? durationMs;
  final int sizeBytes, addedAtMs;
  final BrowserDownloadRecord? downloadRecord;

  bool get isOfflineCache => source == BrowserAudioTrackSource.offlineCache;
  String get searchKey => '$title ${artist ?? ""} ${album ?? ""} $folder $genre $subtitle $formatBadge'.toLowerCase();
  String? get formattedDuration =>
      durationMs != null && durationMs! > 0 ? formatDuration(Duration(milliseconds: durationMs!)) : null;

  static const Set<String> _audioExts = {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac', 'webm'};
  static final RegExp _ytIdRe = RegExp(r'(?:[?&]v=|youtu\.be\/|\/vi\/)([A-Za-z0-9_-]{11})');

  /// Extrae el `videoId` de YouTube desde cualquier URL soportada (`watch?v=`, `youtu.be`, `/vi/`).
  static String? extractYoutubeVideoId(String? url) {
    if (url == null || url.isEmpty) return null;
    return _ytIdRe.firstMatch(url)?.group(1);
  }

  /// Indica si un registro de descarga corresponde a un archivo de audio reproducible.
  static bool isAudioDownload(BrowserDownloadRecord r) {
    if (r.status != BrowserDownloadStatus.completed || r.savedPath.isEmpty) return false;
    return r.mimeType.toLowerCase().startsWith('audio/') || _audioExts.contains(_extensionOf(r.filename));
  }

  /// Construye un [BrowserAudioTrack] desde una descarga verificada en `browserDownloadsProvider`.
  factory BrowserAudioTrack.fromDownload(BrowserDownloadRecord r) {
    final uri = r.savedPath.startsWith('content://') || r.savedPath.startsWith('file://')
        ? Uri.parse(r.savedPath)
        : Uri.file(r.savedPath);
    final ext = _extensionOf(r.filename).toUpperCase();
    final folder = r.savedPath.startsWith('content://media/external/audio')
        ? 'Music/NanoAI'
        : r.savedPath.contains('NanoAI/Music')
        ? 'NanoAI/Music'
        : r.sourceUrl.isEmpty
        ? 'Importadas'
        : 'Descargas';
    final title = cleanTitle(r.filename);
    final genre = BrowserAudioGenreClassifier.classify(title: title, folder: folder);
    return BrowserAudioTrack(
      id: 'dl:${r.id}',
      title: title,
      subtitle: '$genre · $folder · ${r.formattedSize}',
      uri: uri,
      source: BrowserAudioTrackSource.downloaded,
      mimeType: r.mimeType,
      formatBadge: ext.isNotEmpty ? ext : 'AUDIO',
      sizeLabel: r.formattedSize,
      folder: folder,
      genre: genre,
      sizeBytes: r.sizeBytes > 0 ? r.sizeBytes : r.receivedBytes,
      addedAtMs: r.createdAt.millisecondsSinceEpoch,
      videoId: extractYoutubeVideoId(r.sourceUrl),
      downloadRecord: r,
    );
  }

  /// Construye un [BrowserAudioTrack] desde un registro real de `MediaStore`.
  factory BrowserAudioTrack.fromMediaStore(Map<String, dynamic> raw) {
    final uriStr = (raw['uri'] ?? '').toString();
    final filename = (raw['filename'] ?? 'audio.mp3').toString();
    final rawTitle = (raw['title'] ?? '').toString().trim();
    final artist = (raw['artist'] ?? '').toString().trim();
    final album = (raw['album'] ?? '').toString().trim();
    final folder = (raw['folder'] ?? 'Música').toString().trim();
    final rawGenre = (raw['genre'] ?? '').toString().trim();
    final art = (raw['artworkPath'] ?? '').toString().trim();
    final sizeBytes = (raw['sizeBytes'] as num?)?.toInt() ?? 0;
    final durMs = (raw['durationMs'] as num?)?.toInt();
    final ext = _extensionOf(filename).toUpperCase();
    final sizeLabel = formatBytes(sizeBytes);
    final title = rawTitle.isNotEmpty ? cleanTitle(rawTitle) : cleanTitle(filename);
    final genre = BrowserAudioGenreClassifier.classify(
      rawGenre: rawGenre, title: title, artist: artist, album: album, folder: folder,
    );
    return BrowserAudioTrack(
      id: 'ms:${raw['id'] ?? uriStr}',
      title: title,
      subtitle: artist.isNotEmpty ? '$artist · $genre · $sizeLabel' : '$genre · $folder · $sizeLabel',
      uri: Uri.parse(uriStr),
      source: BrowserAudioTrackSource.downloaded,
      mimeType: (raw['mimeType'] ?? 'audio/mpeg').toString(),
      formatBadge: ext.isNotEmpty ? ext : 'AUDIO',
      sizeLabel: sizeLabel,
      artist: artist.isNotEmpty ? artist : null,
      album: album.isNotEmpty ? album : null,
      folder: folder.isNotEmpty ? folder : 'Música',
      genre: genre,
      durationMs: durMs != null && durMs > 0 ? durMs : null,
      sizeBytes: sizeBytes,
      addedAtMs: (raw['addedAtMs'] as num?)?.toInt() ?? 0,
      artworkPath: art.isNotEmpty ? art : null,
    );
  }

  /// Devuelve una copia con la carátula local ya resuelta.
  BrowserAudioTrack copyWithArtwork({String? artworkPath, String? videoId}) => BrowserAudioTrack(
    id: id, title: title, subtitle: subtitle, uri: uri, source: source, mimeType: mimeType,
    formatBadge: formatBadge, sizeLabel: sizeLabel, artist: artist, album: album,
    folder: folder, genre: genre, durationMs: durationMs, sizeBytes: sizeBytes,
    addedAtMs: addedAtMs, videoId: videoId ?? this.videoId,
    artworkPath: artworkPath ?? this.artworkPath, downloadRecord: downloadRecord,
  );

  /// Limpia extensión y separadores de nombre de archivo para mostrar un título legible.
  static String cleanTitle(String raw) {
    var name = raw.trim();
    final dot = name.lastIndexOf('.');
    if (dot > 0 && name.length - dot <= 6) {
      final ext = name.substring(dot + 1).toLowerCase();
      if (_audioExts.contains(ext) || ext == 'mp4') name = name.substring(0, dot);
    }
    name = name.replaceAll('_', ' ').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return name.isEmpty ? 'Pista sin título' : name;
  }

  /// Formatea bytes de forma legible (`KB` / `MB`).
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Formatea una duración como `m:ss` (o `h:mm:ss` si supera una hora).
  static String formatDuration(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final ss = (total % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
  }

  static String _extensionOf(String filename) {
    final dot = filename.lastIndexOf('.');
    return (dot <= 0 || dot >= filename.length - 1) ? '' : filename.substring(dot + 1).toLowerCase();
  }
}
