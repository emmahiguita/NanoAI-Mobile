import 'dart:io';
import 'package:flutter/cupertino.dart';
import '../models/nano_profile_data.dart';

/// Utilidades puras de validación, presets de portada, iconos Cupertino y compartido.
///
/// - QUÉ HACE: Centraliza presets de portada, mapeo de iconos `CupertinoIcons` por red,
///   normalización de `@usuario`, validación estricta de URLs y resumen compartible.
/// - POR QUÉ: Mantiene una única familia iconográfica oficial y evita duplicar reglas.
const int kNanoMaxGalleryPhotos = 12;

const List<String> kNanoSocialNetworks = [
  'Instagram',
  'TikTok',
  'GitHub',
  'YouTube',
  'Facebook',
  'X',
  'LinkedIn',
  'Threads',
  'Telegram',
  'Discord',
  'WhatsApp',
  'Twitch',
  'Sitio web',
  'Otra',
];

/// Definición de un degradado predeterminado para la portada del perfil.
class NanoCoverPreset {
  final String id;
  final String label;
  final List<Color> colors;

  const NanoCoverPreset({
    required this.id,
    required this.label,
    required this.colors,
  });
}

const List<NanoCoverPreset> kNanoCoverPresets = [
  NanoCoverPreset(
    id: 'indigo',
    label: 'Índigo',
    colors: [Color(0xFF33265A), Color(0xFF1A2238), Color(0xFF0E1521)],
  ),
  NanoCoverPreset(
    id: 'ocean',
    label: 'Océano',
    colors: [Color(0xFF0F3D5E), Color(0xFF132A46), Color(0xFF0A1424)],
  ),
  NanoCoverPreset(
    id: 'emerald',
    label: 'Esmeralda',
    colors: [Color(0xFF0E4A42), Color(0xFF132E33), Color(0xFF0B181E)],
  ),
  NanoCoverPreset(
    id: 'sunset',
    label: 'Ocaso',
    colors: [Color(0xFF6B2D42), Color(0xFF35213B), Color(0xFF151624)],
  ),
  NanoCoverPreset(
    id: 'graphite',
    label: 'Grafito',
    colors: [Color(0xFF343C4A), Color(0xFF1F2530), Color(0xFF11151C)],
  ),
  NanoCoverPreset(
    id: 'obsidian',
    label: 'Obsidiana',
    colors: [Color(0xFF1E1B2E), Color(0xFF12141D), Color(0xFF090B10)],
  ),
];

/// Obtiene el preset de portada por [id], usando Índigo como respaldo seguro.
NanoCoverPreset nanoCoverPresetById(String id) => kNanoCoverPresets.firstWhere(
  (preset) => preset.id == id,
  orElse: () => kNanoCoverPresets.first,
);

/// Devuelve el icono `CupertinoIcons` coherente para cada plataforma social.
IconData nanoSocialIcon(String network) => switch (network) {
  'Instagram' => CupertinoIcons.camera,
  'TikTok' => CupertinoIcons.music_note_2,
  'GitHub' => CupertinoIcons.chevron_left_slash_chevron_right,
  'YouTube' => CupertinoIcons.play_circle,
  'Facebook' => CupertinoIcons.person_2,
  'X' => CupertinoIcons.at,
  'LinkedIn' => CupertinoIcons.briefcase,
  'Threads' => CupertinoIcons.chat_bubble_text,
  'Telegram' => CupertinoIcons.paperplane,
  'Discord' => CupertinoIcons.game_controller,
  'WhatsApp' => CupertinoIcons.chat_bubble,
  'Twitch' => CupertinoIcons.tv,
  _ => CupertinoIcons.link,
};

/// Sugerencia de formato según la plataforma elegida en el editor de redes.
String nanoSocialHint(String platform) => switch (platform) {
  'Instagram' => '@usuario o instagram.com/usuario',
  'TikTok' => '@usuario o tiktok.com/@usuario',
  'GitHub' => '@usuario o github.com/usuario',
  'YouTube' => '@canal o youtube.com/@canal',
  'X' => '@usuario o x.com/usuario',
  'LinkedIn' => 'usuario o linkedin.com/in/usuario',
  'Threads' => '@usuario o threads.net/@usuario',
  'Telegram' => '@usuario o t.me/usuario',
  'Twitch' => 'usuario o twitch.tv/usuario',
  'WhatsApp' => '573001234567 o wa.me/573001234567',
  _ => 'https://tu-sitio.com',
};

/// Normaliza el alias quitando arrobas repetidas y convirtiendo a minúsculas.
String nanoNormalizeUsername(String raw) =>
    raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();

/// Valida longitud y caracteres permitidos para `@usuario`.
String? nanoValidateUsername(String? raw) {
  final value = nanoNormalizeUsername(raw ?? '');
  if (value.isEmpty) return null;
  if (value.length < 2) return 'Mínimo 2 caracteres';
  if (!RegExp(r'^[a-z0-9._-]+$').hasMatch(value)) {
    return 'Solo letras, números, punto, guion y guion bajo';
  }
  return null;
}

/// Valida una URL exigiendo esquema `http/https`, sin espacios y dominio real con punto.
Uri? nanoValidateUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.contains(RegExp(r'\s'))) return null;
  final normalized = trimmed.contains('://') ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(normalized);
  if (uri == null || !uri.hasAuthority) return null;
  if (uri.scheme != 'https' && uri.scheme != 'http') return null;
  final host = uri.host;
  if (host.isEmpty || !host.contains('.') || host.startsWith('.') || host.endsWith('.')) {
    return null;
  }
  return uri;
}

/// Expande un `@usuario` o número a la URL canónica de [platform], o valida una URL directa.
Uri? nanoBuildSocialUrl(String platform, String rawInput) {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.contains('://') || trimmed.contains('.')) {
    return nanoValidateUrl(trimmed);
  }
  final handle = trimmed.replaceFirst(RegExp(r'^@+'), '');
  if (handle.isEmpty || handle.contains(RegExp(r'\s'))) return null;
  final built = switch (platform) {
    'Instagram' => 'https://instagram.com/$handle',
    'TikTok' => 'https://tiktok.com/@$handle',
    'GitHub' => 'https://github.com/$handle',
    'YouTube' => 'https://youtube.com/@$handle',
    'Facebook' => 'https://facebook.com/$handle',
    'X' => 'https://x.com/$handle',
    'LinkedIn' => 'https://linkedin.com/in/$handle',
    'Threads' => 'https://threads.net/@$handle',
    'Telegram' => 'https://t.me/$handle',
    'Twitch' => 'https://twitch.tv/$handle',
    'WhatsApp' => 'https://wa.me/${handle.replaceAll(RegExp(r'[^0-9]'), '')}',
    _ => '',
  };
  return built.isEmpty ? null : nanoValidateUrl(built);
}

/// Crea el [ImageProvider] sin ejecutar I/O síncrono en el hilo de renderizado.
ImageProvider? nanoImageProvider(String? path) {
  if (path == null || path.trim().isEmpty) return null;
  final trimmed = path.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return NetworkImage(trimmed);
  }
  return FileImage(File(trimmed));
}

/// Formatea un texto limpio listo para compartir el perfil vía `SharePlus`.
String nanoProfileShareSummary(NanoProfileData data, String displayName) {
  final lines = <String>[
    displayName.trim().isEmpty ? 'Perfil Nano' : displayName.trim(),
    if (data.username.trim().isNotEmpty) '@${data.username.trim()}',
    if (data.role.trim().isNotEmpty) data.role.trim(),
    if (data.bio.trim().isNotEmpty) '\n${data.bio.trim()}',
    if (data.location.trim().isNotEmpty) 'Ubicación: ${data.location.trim()}',
    if (data.website.trim().isNotEmpty) 'Web: ${data.website.trim()}',
    if (data.publicEmail.trim().isNotEmpty) 'Contacto: ${data.publicEmail.trim()}',
    if (data.socialLinks.isNotEmpty)
      '\nRedes:\n${data.socialLinks.map((s) => '• ${s.platform}: ${s.url}').join('\n')}',
  ];
  return lines.join('\n').trim();
}
