// parsed_media_message_rules.part.dart — Reglas y clasificadores multimedia para ParsedMediaMessage.
//
// QUÉ HACE:
// Agrupa extensiones soportadas, expresiones regulares de URLs/YouTube y detección de
// notificaciones singulares y plurales de WhatsApp (fotos, vídeos, audios y Ver una sola vez).
//
// CÓMO FUNCIONA:
// Se compila como `part` de `parsed_media_message.dart` exponiendo clasificadores puros y
// deterministas sin estado compartido ni dependencias de UI.
//
// POR QUÉ EXISTE:
// Separa reglas léxicas del ensamblaje del modelo para cumplir SRP y límite estricto < 200 líneas.
part of 'parsed_media_message.dart';

abstract final class _ParsedMediaRules {
  static final urlRegex = RegExp(
    r'(https?:\/\/[^\s]+|www\.[^\s]+)',
    caseSensitive: false,
  );
  static final ytRegex = RegExp(
    r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})',
    caseSensitive: false,
  );
  static final pluralPhotoRe = RegExp(
    r'(?:envi[oó]|sent)\s+(?:una\s+|\d+\s+)(?:fotos?|im[aá]gen(?:es)?|photos?)|📷\s*\d+\s*(?:fotos?|photos?)',
  );
  static final pluralVideoRe = RegExp(
    r'(?:envi[oó]|sent)\s+(?:un\s+|\d+\s+)v[ií]deos?|🎥\s*\d+\s*v[ií]deos?',
  );

  static const imageExts = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp'};
  static const videoExts = {'.mp4', '.mov', '.mkv', '.webm', '.avi', '.3gp'};
  static const pdfExts = {'.pdf'};
  static const audioExts = {'.opus', '.m4a', '.mp3', '.ogg', '.wav', '.aac'};
  static const docExts = {
    '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.zip', '.rar', '.txt',
  };

  static bool hasAny(String text, List<String> matches) =>
      matches.any(text.contains);

  static String cleanMatchedUrl(String raw) =>
      raw.replaceFirst(RegExp(r'[\]\[(){}.,;:!?]+$'), '');

  static bool isImageUrl(String u) =>
      imageExts.any((e) => u.split('?').first.toLowerCase().endsWith(e)) ||
      u.contains('images.unsplash.com') ||
      u.contains('i.imgur.com');

  static bool isVideoUrl(String u) =>
      videoExts.any((e) => u.split('?').first.toLowerCase().endsWith(e));

  static bool isPdfUrl(String u) =>
      pdfExts.any((e) => u.split('?').first.toLowerCase().endsWith(e));

  static bool isPhotoNotif(String low) =>
      pluralPhotoRe.hasMatch(low) ||
      hasAny(low, ['📷 foto', '📷 imagen', '📷 photo']) ||
      low == 'foto' ||
      low == 'imagen' ||
      low == '1 foto';

  static bool isVideoNotif(String low) =>
      pluralVideoRe.hasMatch(low) ||
      hasAny(low, ['🎥 video']) ||
      low == 'video' ||
      low == '1 video';

  static bool isAudioNotif(String low) =>
      hasAny(low, [
        'mensaje de voz',
        'nota de voz',
        'envió un audio',
        'envio un audio',
        '🎤 audio',
        '🎤 nota de voz',
      ]) ||
      low == 'audio';

  static bool isViewOnceNotif(String low) => hasAny(low, [
    'ver una sola vez',
    'view once',
    'una sola vez',
    '📷 1 foto',
    '🎥 1 video',
  ]);

  static bool isPlaceholderLine(String tl) =>
      pluralPhotoRe.hasMatch(tl) ||
      pluralVideoRe.hasMatch(tl) ||
      hasAny(tl, ['📷 foto', '🎥 video', '🎤 nota de voz', 'ver una sola vez']);

  static bool isLocalPath(String t) =>
      t.startsWith('/') ||
      t.startsWith('file://') ||
      t.contains(r':\') ||
      t.contains('/storage/') ||
      t.contains('/data/');
}
