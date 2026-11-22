// nano_media_detector.dart — Detecta recursos descargables desde texto o URL.
// QUÉ: Extrae recursos verificados por HTTP o por el motor nativo de 3 niveles
//      (yt-dlp/gallery-dl en rootfs, APIs sociales directas y WebView Sniffer).
// CÓMO: Sonda acotada con validación SSRF y soporte multiformato (Video, MP3, Foto).
// POR QUÉ: Evita ofrecer páginas HTML como si fueran videos y soporta X, TikTok,
//          Instagram, Facebook, YouTube, Reddit, Pinterest y Vimeo sin API de pago.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'nano_ai_models.dart';
import 'nano_media_format.dart';
import 'nano_media_html_extractor.dart';

class _ProbedResource {
  const _ProbedResource(this.resource, this.html);
  final NanoMediaResource? resource;
  final String? html;
}

class NanoMediaDetector {
  const NanoMediaDetector({http.Client Function()? clientFactory, MethodChannel? channel})
    : _clientFactory = clientFactory,
      _channel = channel ?? const MethodChannel('dev.nanoai/floating');

  final http.Client Function()? _clientFactory;
  final MethodChannel _channel;
  static const _extractor = NanoMediaHtmlExtractor();
  static final _urlRegex = RegExp(r'https?://[^\s<>")]+', caseSensitive: false);
  static const _timeout = Duration(seconds: 6);
  static const _maxRedirects = 5;
  static const _maxHtmlBytes = 256 * 1024;
  static const _socialDomains = [
    'youtube.com', 'youtu.be', 'twitter.com', 'x.com', 't.co', 'instagram.com', 'instagr.am',
    'tiktok.com', 'vm.tiktok.com', 'facebook.com', 'fb.watch', 'fb.com', 'reddit.com', 'redd.it',
    'v.redd.it', 'pinterest.com', 'pin.it', 'vimeo.com', 'dailymotion.com', 'threads.net', 'bsky.app', 'soundcloud.com',
  ];

  Future<List<NanoMediaResource>> detect(String input) async {
    final rawUrl = _urlRegex.firstMatch(input)?.group(0);
    final source = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (source == null || !NanoMediaFormat.isWebUri(source)) return const [];

    final client = _clientFactory != null ? _clientFactory() : http.Client();
    try {
      final initial = await _probe(client, source);
      if (initial?.resource != null) return [initial!.resource!];

      final found = <NanoMediaResource>[];
      final seen = <String>{};
      final html = initial?.html;
      if (html != null && html.isNotEmpty) {
        for (final candidate in _extractor.extract(html, source)) {
          final uri = Uri.tryParse(candidate.url);
          if (uri == null || !seen.add(uri.toString())) continue;
          final probed = await _probe(client, uri, template: candidate);
          if (probed?.resource != null) {
            found.add(probed!.resource!);
            if (found.length >= 6) break;
          }
        }
      }
      if (_isSocialHost(source.host)) {
        final resolvedList = await _resolveSocialMedia(client, source);
        for (final item in resolvedList.reversed) {
          if (seen.add('${item.type.name}:${item.url}')) found.insert(0, item);
        }
      }
      return found;
    } catch (_) {
      return const [];
    } finally {
      client.close();
    }
  }

  Future<_ProbedResource?> _probe(http.Client client, Uri start, {NanoMediaResource? template}) async {
    var current = start;
    for (var redirects = 0; redirects <= _maxRedirects; redirects++) {
      if (!NanoMediaFormat.isWebUri(current)) return null;
      final response = await _get(client, current);
      if (response == null) return null;
      if (response.isRedirect || const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final location = response.headers['location'];
        await response.stream.drain<void>();
        if (location == null) return null;
        current = current.resolve(location);
        continue;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.stream.drain<void>();
        return null;
      }
      final mime = NanoMediaFormat.mime(response.headers['content-type']);
      if (mime.contains('text/html')) return _ProbedResource(null, await _readHtml(response));
      await response.stream.drain<void>();
      final type = NanoMediaFormat.detect(current, mime);
      if (type == null) return null;
      return _ProbedResource(
        NanoMediaResource(
          url: current.toString(),
          type: type,
          title: template?.title ?? _extractor.extractFilename(current),
          estimatedBytes: _parseSize(response.headers),
          quality: template?.quality,
          mimeType: mime.isEmpty ? null : mime,
          sourceUrl: template?.sourceUrl ?? start.toString(),
          thumbnailUrl: template?.thumbnailUrl ??
              NanoMediaFormat.thumbnailForUri(start) ??
              NanoMediaFormat.thumbnailForUri(current),
        ),
        null,
      );
    }
    return null;
  }

  int? _parseSize(Map<String, String> headers) {
    final range = headers['content-range'];
    if (range != null && range.contains('/')) {
      final total = int.tryParse(range.split('/').last.trim());
      if (total != null && total > 0) return total;
    }
    final len = int.tryParse(headers['content-length'] ?? '');
    return (len != null && len > 1) ? len : null;
  }

  Future<http.StreamedResponse?> _get(http.Client client, Uri uri) async {
    try {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers['User-Agent'] = 'Mozilla/5.0 (Android; NanoAI)'
        ..headers['Range'] = 'bytes=0-0';
      return await client.send(request).timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  Future<String> _readHtml(http.StreamedResponse response) async {
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(_timeout)) {
      final remaining = _maxHtmlBytes - bytes.length;
      if (remaining <= 0) break;
      bytes.addAll(chunk.length > remaining ? chunk.take(remaining) : chunk);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  bool _isSocialHost(String host) {
    final clean = host.toLowerCase();
    return _socialDomains.any((d) => clean == d || clean.endsWith('.$d'));
  }

  Future<List<NanoMediaResource>> _resolveSocialMedia(http.Client client, Uri source) async {
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('resolveMedia', {'url': source.toString(), 'audioOnly': false})
          .timeout(const Duration(seconds: 15));
      if (raw?['ok'] != true) return const [];
      final service = raw?['sourceService']?.toString() ?? 'Social';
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
          final thumb = entry['thumbnail']?.toString() ?? NanoMediaFormat.thumbnailForUri(source);
          items.add(NanoMediaResource(
            url: u.toString(),
            type: type,
            title: '[$service] $name',
            quality: entry['quality']?.toString() ?? type.name.toUpperCase(),
            mimeType: entry['mimeType']?.toString(),
            estimatedBytes: (entry['sizeBytes'] as num?)?.toInt(),
            sourceUrl: source.toString(),
            thumbnailUrl: thumb,
          ));
        }
        if (items.isNotEmpty) return items;
      }
      final uri = Uri.tryParse(raw?['downloadUrl']?.toString() ?? '');
      if (uri == null || !NanoMediaFormat.isWebUri(uri)) return const [];
      final verified = (await _probe(client, uri))?.resource;
      if (verified == null) return const [];
      final name = raw?['filename']?.toString() ?? verified.title;
      return [NanoMediaResource(url: verified.url, type: verified.type, title: '[$service] $name', quality: 'Directo', mimeType: verified.mimeType, estimatedBytes: verified.estimatedBytes, sourceUrl: source.toString(), thumbnailUrl: NanoMediaFormat.thumbnailForUri(source) ?? verified.thumbnailUrl)];
    } catch (_) {
      return const [];
    }
  }
}
