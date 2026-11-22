/// Entidades auxiliares del perfil visual de Nano Mobile (redes y fotos).
///
/// - QUÉ HACE: Define [NanoSocialLink] y [NanoProfilePhoto] con serialización JSON
///   compatible con versiones anteriores del almacenamiento local.
/// - CÓMO SE CONECTA: Consumidas por [NanoProfileData], secciones visuales y modales.
/// - POR QUÉ: Aplica Responsabilidad Única (SRP) separando colecciones de la raíz.
class NanoSocialLink {
  final String platform;
  final String url;
  final String label;

  /// Crea un enlace social con [platform], [url] normalizada y [label] opcional.
  const NanoSocialLink({
    required this.platform,
    required this.url,
    this.label = '',
  });

  /// Reconstruye un enlace desde JSON usando `'Otra'` como plataforma de respaldo.
  factory NanoSocialLink.fromJson(Map<String, dynamic> json) => NanoSocialLink(
    platform: json['platform'] as String? ?? 'Otra',
    url: json['url'] as String? ?? '',
    label: json['label'] as String? ?? '',
  );

  /// Serializa el enlace omitiendo `label` cuando está vacío para mantener JSON compacto.
  Map<String, String> toJson() => {
    'platform': platform,
    'url': url,
    if (label.isNotEmpty) 'label': label,
  };
}

/// Elemento de galería local con ruta en disco y pie de foto editable.
class NanoProfilePhoto {
  final String path;
  final String caption;

  const NanoProfilePhoto({required this.path, this.caption = ''});

  /// Devuelve una copia actualizando solo ruta o pie de foto.
  NanoProfilePhoto copyWith({String? path, String? caption}) =>
      NanoProfilePhoto(
        path: path ?? this.path,
        caption: caption ?? this.caption,
      );

  /// Acepta tanto `String` heredado (`photoPaths`) como `Map` estructurado (`photos`).
  factory NanoProfilePhoto.fromDynamic(dynamic raw) {
    if (raw is String) return NanoProfilePhoto(path: raw);
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      return NanoProfilePhoto(
        path: map['path'] as String? ?? '',
        caption: map['caption'] as String? ?? '',
      );
    }
    return const NanoProfilePhoto(path: '');
  }

  /// Serializa la foto incluyendo `caption` únicamente si tiene contenido.
  Map<String, String> toJson() => {
    'path': path,
    if (caption.isNotEmpty) 'caption': caption,
  };
}
