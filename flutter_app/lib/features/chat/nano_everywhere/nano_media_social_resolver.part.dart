part of 'nano_media_detector.dart';

// nano_media_social_resolver.part.dart — Resolución nativa de video/MP3 para cualquier sitio.
//
// QUÉ HACE:
// Invoca el canal nativo `resolveMedia` (`NanoMediaResolver.kt`: yt-dlp -> Social API ->
// NanoSnaptubeSniffer WebView) y mapea las variantes de Video MP4 y Audio MP3/M4A.
//
// POR QUÉ:
// Mantiene `nano_media_detector.dart` por debajo de 200 líneas (SRP).

extension _NanoMediaSocialResolver on NanoMediaDetector {
  bool _wantsAudioOnly(String input) => RegExp(
    r'\b(mp3|audio|m[uú]sica|canci[oó]n|solo audio)\b',
    caseSensitive: false,
  ).hasMatch(input);

  Future<List<NanoMediaResource>> _resolveSocialMedia(
    http.Client client,
    Uri source, {
    bool audioOnly = false,
  }) async {
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('resolveMedia', {
            'url': source.toString(),
            'audioOnly': audioOnly,
          })
          .timeout(const Duration(seconds: 15));
      if (raw?['ok'] != true) return const [];
      final service = raw?['sourceService']?.toString() ?? 'Web';
      final rawFormats = raw?['formats'];
      if (rawFormats is List && rawFormats.isNotEmpty) {
        final items = <NanoMediaResource>[];
        for (final entry in rawFormats.whereType<Map>()) {
          final u = Uri.tryParse(entry['url']?.toString() ?? '');
          if (u == null || !NanoMediaFormat.isWebUri(u)) continue;
          final type = switch (entry['kind']?.toString()) {
            'audio' => NanoMediaType.audio,
            'image' => NanoMediaType.image,
            _ => NanoMediaType.video,
          };
          final name = entry['filename']?.toString() ?? 'nano_${type.name}.mp4';
          final rawTitle = entry['title']?.toString().trim() ?? '';
          final duration = entry['duration']?.toString().trim() ?? '';
          final thumb =
              entry['thumbnail']?.toString() ?? NanoMediaFormat.thumbnailForUri(source);
          final qualityBase = entry['quality']?.toString() ?? type.name.toUpperCase();
          items.add(
            NanoMediaResource(
              url: u.toString(),
              type: type,
              title: rawTitle.isNotEmpty ? '[$service] $rawTitle' : '[$service] $name',
              quality: duration.isNotEmpty ? '$qualityBase · $duration' : qualityBase,
              mimeType: entry['mimeType']?.toString(),
              estimatedBytes: (entry['sizeBytes'] as num?)?.toInt(),
              sourceUrl: source.toString(),
              thumbnailUrl: thumb,
            ),
          );
        }
        if (items.isNotEmpty) return items;
      }
      final uri = Uri.tryParse(raw?['downloadUrl']?.toString() ?? '');
      if (uri == null || !NanoMediaFormat.isWebUri(uri)) return const [];
      final verified = (await _probe(client, uri))?.resource;
      if (verified == null) return const [];
      final name = raw?['filename']?.toString() ?? verified.title;
      return [
        NanoMediaResource(
          url: verified.url,
          type: verified.type,
          title: '[$service] $name',
          quality: 'Directo',
          mimeType: verified.mimeType,
          estimatedBytes: verified.estimatedBytes,
          sourceUrl: source.toString(),
          thumbnailUrl:
              NanoMediaFormat.thumbnailForUri(source) ?? verified.thumbnailUrl,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }
}
