// parsed_media_message.dart
//
// QUÉ HACE:
// Analiza y clasifica mensajes entrantes y salientes detectando fotos, videos, audios,
// notas de voz de WhatsApp, enlaces enriquecidos y documentos.
//
// CÓMO FUNCIONA:
// - Delega patrones léxicos y expresiones regulares en `parsed_media_message_rules.part.dart`.
// - Reconoce notificaciones singulares y plurales de WhatsApp ("📷 Envió 3 fotos.", "🎥 Envió un video.").
// - Extrae etiquetas estructuradas como [Imagen: ...], [Video: ...], [Audio: ...], [VerUnaVez: ...].
//
// POR QUÉ:
// Separa la lógica de parsing del renderizado visual (SRP - SOLID) manteniéndose < 200 líneas.

library;

part 'parsed_media_message_rules.part.dart';

/// Modelo inmutable con la clasificación de contenido multimedia de un mensaje.
class ParsedMediaMessage {
  final String cleanText;
  final List<String> images;
  final List<String> videos;
  final List<String> youTubeIds;
  final List<String> pdfs;
  final List<String> links;
  final List<String> audios;
  final List<String> otherFiles;
  final bool isPhotoNotification;
  final bool isVideoNotification;
  final bool isAudioNotification;
  final bool isViewOnce;
  final String? viewOncePath;
  final bool isViewOnceVideo;

  const ParsedMediaMessage({
    required this.cleanText,
    this.images = const [],
    this.videos = const [],
    this.youTubeIds = const [],
    this.pdfs = const [],
    this.links = const [],
    this.audios = const [],
    this.otherFiles = const [],
    this.isPhotoNotification = false,
    this.isVideoNotification = false,
    this.isAudioNotification = false,
    this.isViewOnce = false,
    this.viewOncePath,
    this.isViewOnceVideo = false,
  });

  /// Indica si el mensaje contiene un recurso renderizable o una notificación multimedia.
  bool get hasMedia =>
      images.isNotEmpty ||
      videos.isNotEmpty ||
      pdfs.isNotEmpty ||
      links.isNotEmpty ||
      audios.isNotEmpty ||
      otherFiles.isNotEmpty ||
      isPhotoNotification ||
      isVideoNotification ||
      isAudioNotification ||
      isViewOnce;

  static const imageExts = _ParsedMediaRules.imageExts;
  static const videoExts = _ParsedMediaRules.videoExts;
  static const pdfExts = _ParsedMediaRules.pdfExts;
  static const audioExts = _ParsedMediaRules.audioExts;
  static const docExts = _ParsedMediaRules.docExts;

  static bool isImageUrl(String u) => _ParsedMediaRules.isImageUrl(u);
  static bool isVideoUrl(String u) => _ParsedMediaRules.isVideoUrl(u);
  static bool isPdfUrl(String u) => _ParsedMediaRules.isPdfUrl(u);

  /// Analiza texto crudo y clasifica medios y texto limpio.
  factory ParsedMediaMessage.parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return const ParsedMediaMessage(cleanText: '');

    final low = text.toLowerCase();
    final isPhoto = _ParsedMediaRules.isPhotoNotif(low);
    final isVideo = _ParsedMediaRules.isVideoNotif(low);
    final isAudio = _ParsedMediaRules.isAudioNotif(low);
    final isViewOnce = _ParsedMediaRules.isViewOnceNotif(low);

    String? viewOncePath;
    var isViewOnceVideo = low.contains('video');
    final images = <String>[],
        videos = <String>[],
        ytIds = <String>[],
        pdfs = <String>[],
        links = <String>[],
        audios = <String>[],
        docs = <String>[],
        cleanLines = <String>[];

    for (final line in text.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || _ParsedMediaRules.isPlaceholderLine(t.toLowerCase())) continue;

      if (t.startsWith('[VerUnaVez:') && t.endsWith(']')) {
        viewOncePath = t.substring(11, t.length - 1).trim();
        if (videoExts.any((e) => viewOncePath!.toLowerCase().endsWith(e))) isViewOnceVideo = true;
        continue;
      }
      if (t == '[VerUnaVez]') continue;
      if (_extractTag(t, '[Imagen:', images) ||
          _extractTag(t, '[Foto:', images) ||
          _extractTag(t, '[PDF:', pdfs) ||
          _extractTag(t, '[Video:', videos) ||
          _extractTag(t, '[Archivo:', docs) ||
          _extractTag(t, '[Audio:', audios)) {
        continue;
      }

      if (_ParsedMediaRules.isLocalPath(t)) {
        final p = t.toLowerCase();
        if (imageExts.any(p.endsWith)) { images.add(t); continue; }
        if (videoExts.any(p.endsWith)) { videos.add(t); continue; }
        if (pdfExts.any(p.endsWith)) { pdfs.add(t); continue; }
        if (audioExts.any(p.endsWith)) { audios.add(t); continue; }
        if (docExts.any(p.endsWith)) { docs.add(t); continue; }
      }

      for (final m in _ParsedMediaRules.urlRegex.allMatches(t)) {
        final url = _ParsedMediaRules.cleanMatchedUrl(m.group(0)!);
        final yt = _ParsedMediaRules.ytRegex.firstMatch(url);
        if (yt != null) {
          final id = yt.group(1)!;
          if (!ytIds.contains(id)) ytIds.add(id);
          if (!videos.contains(url)) videos.add(url);
        } else if (isImageUrl(url)) {
          if (!images.contains(url)) images.add(url);
        } else if (isPdfUrl(url)) {
          if (!pdfs.contains(url)) pdfs.add(url);
        } else if (isVideoUrl(url)) {
          if (!videos.contains(url)) videos.add(url);
        } else if (audioExts.any((e) => url.split('?').first.toLowerCase().endsWith(e))) {
          if (!audios.contains(url)) audios.add(url);
        } else if (!links.contains(url)) {
          links.add(url);
        }
      }
      cleanLines.add(line);
    }

    return ParsedMediaMessage(
      cleanText: cleanLines.join('\n').trim(),
      images: images,
      videos: videos,
      youTubeIds: ytIds,
      pdfs: pdfs,
      links: links,
      audios: audios,
      otherFiles: docs,
      isPhotoNotification: isPhoto && images.isEmpty,
      isVideoNotification: isVideo && videos.isEmpty,
      isAudioNotification: isAudio && audios.isEmpty,
      isViewOnce: isViewOnce,
      viewOncePath: viewOncePath,
      isViewOnceVideo: isViewOnceVideo,
    );
  }

  static bool _extractTag(String t, String prefix, List<String> dest) {
    if (!t.startsWith(prefix) || !t.endsWith(']')) return false;
    dest.add(t.substring(prefix.length, t.length - 1).trim());
    return true;
  }
}
