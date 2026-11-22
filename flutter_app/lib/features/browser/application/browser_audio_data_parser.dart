import 'package:audio_service/audio_service.dart';

/// Convierte datos sin procesar del puente JS a objetos del sistema multimedia.
abstract final class BrowserAudioDataParser {
  static double positiveNumber(Object? value, double fallback) =>
      value is num && value.isFinite && value >= 0 ? value.toDouble() : fallback;

  static Duration duration(Object? value) => Duration(
        milliseconds:
            (positiveNumber(value, 0).clamp(0, 31536000) * 1000).round(),
      );

  static Uri? artwork(Object? value) {
    final uri = Uri.tryParse(value?.toString() ?? '');
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http')
        ? uri
        : null;
  }

  static MediaItem toMediaItem(String sourceId, Map data, Duration dur) {
    final title = data['title']?.toString().trim() ?? '';
    return MediaItem(
      id: '$sourceId:${data['mediaId'] ?? ''}',
      title: title.isEmpty ? 'Audio del navegador' : title,
      artist: data['artist']?.toString(),
      duration: dur > Duration.zero ? dur : null,
      artUri: artwork(data['artwork']),
    );
  }
}
