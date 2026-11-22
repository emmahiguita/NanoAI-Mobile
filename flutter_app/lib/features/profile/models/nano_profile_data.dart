import 'nano_profile_items.dart';

export 'nano_profile_items.dart';

/// Estado inmutable del perfil visual editable de Nano Mobile.
///
/// - QUÉ HACE: Agrupa identidad, portada, tarjeta profesional, redes y galería.
/// - CÓMO SE CONECTA: `NanoProfileStorage` lo persiste en disco y proyecta los
///   campos canónicos sobre `AccountProfile` en `sessionGateProvider`.
/// - POR QUÉ: Mantiene inmutabilidad para evitar efectos secundarios en UI.
class NanoProfileData {
  final String name;
  final String username;
  final String role;
  final String statusBadge;
  final String bio;
  final String location;
  final String website;
  final String publicEmail;
  final List<String> skills;
  final String cardTitle;
  final String cardSubtitle;
  final String cardStyle;
  final bool showCardOnCover;
  final String coverPreset;
  final double coverScrim;
  final String? coverPath;
  final String? avatarPath;
  final List<NanoSocialLink> socialLinks;
  final List<NanoProfilePhoto> photos;

  const NanoProfileData({
    this.name = '',
    this.username = '',
    this.role = '',
    this.statusBadge = '',
    this.bio = '',
    this.location = '',
    this.website = '',
    this.publicEmail = '',
    this.skills = const [],
    this.cardTitle = '',
    this.cardSubtitle = '',
    this.cardStyle = 'glass',
    this.showCardOnCover = true,
    this.coverPreset = 'indigo',
    this.coverScrim = 0.35,
    this.coverPath,
    this.avatarPath,
    this.socialLinks = const [],
    this.photos = const [],
  });

  /// Genera una copia controlada; [clearCover] y [clearAvatar] permiten limpiar rutas.
  NanoProfileData copyWith({
    String? name,
    String? username,
    String? role,
    String? statusBadge,
    String? bio,
    String? location,
    String? website,
    String? publicEmail,
    List<String>? skills,
    String? cardTitle,
    String? cardSubtitle,
    String? cardStyle,
    bool? showCardOnCover,
    String? coverPreset,
    double? coverScrim,
    String? coverPath,
    String? avatarPath,
    bool clearCover = false,
    bool clearAvatar = false,
    List<NanoSocialLink>? socialLinks,
    List<NanoProfilePhoto>? photos,
  }) => NanoProfileData(
    name: name ?? this.name,
    username: username ?? this.username,
    role: role ?? this.role,
    statusBadge: statusBadge ?? this.statusBadge,
    bio: bio ?? this.bio,
    location: location ?? this.location,
    website: website ?? this.website,
    publicEmail: publicEmail ?? this.publicEmail,
    skills: skills ?? this.skills,
    cardTitle: cardTitle ?? this.cardTitle,
    cardSubtitle: cardSubtitle ?? this.cardSubtitle,
    cardStyle: cardStyle ?? this.cardStyle,
    showCardOnCover: showCardOnCover ?? this.showCardOnCover,
    coverPreset: coverPreset ?? this.coverPreset,
    coverScrim: coverScrim ?? this.coverScrim,
    coverPath: clearCover ? null : (coverPath ?? this.coverPath),
    avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
    socialLinks: socialLinks ?? this.socialLinks,
    photos: photos ?? this.photos,
  );

  /// Reconstruye el perfil desde JSON migrando el antiguo nombre fijo y `photoPaths`.
  factory NanoProfileData.fromJson(Map<String, dynamic> json) {
    final links = json['socialLinks'];
    final rawPhotos = json['photos'] ?? json['photoPaths'];
    final rawSkills = json['skills'];
    final rawName = (json['name'] as String? ?? '').trim();
    return NanoProfileData(
      // Limpia el valor heredado hardcodeado para heredar la cuenta autenticada real.
      name: rawName == 'X22emmanuel Higuita' ? '' : rawName,
      username: json['username'] as String? ?? '',
      role: json['role'] as String? ?? '',
      statusBadge: json['statusBadge'] as String? ?? '',
      bio: json['bio'] as String? ?? '',
      location: json['location'] as String? ?? '',
      website: json['website'] as String? ?? '',
      publicEmail: json['publicEmail'] as String? ?? '',
      skills: rawSkills is List
          ? rawSkills.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
          : const [],
      cardTitle: json['cardTitle'] as String? ?? '',
      cardSubtitle: json['cardSubtitle'] as String? ?? '',
      cardStyle: json['cardStyle'] as String? ?? 'glass',
      showCardOnCover: json['showCardOnCover'] as bool? ?? true,
      coverPreset: json['coverPreset'] as String? ?? 'indigo',
      coverScrim: ((json['coverScrim'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 0.85),
      coverPath: json['coverPath'] as String?,
      avatarPath: json['avatarPath'] as String?,
      socialLinks: links is List
          ? links
                .whereType<Map>()
                .map((item) => NanoSocialLink.fromJson(Map<String, dynamic>.from(item)))
                .toList()
          : const [],
      photos: rawPhotos is List
          ? rawPhotos
                .map(NanoProfilePhoto.fromDynamic)
                .where((p) => p.path.isNotEmpty)
                .toList()
          : const [],
    );
  }

  /// Convierte todo el estado a un mapa JSON serializable.
  Map<String, dynamic> toJson() => {
    'name': name,
    'username': username,
    'role': role,
    'statusBadge': statusBadge,
    'bio': bio,
    'location': location,
    'website': website,
    'publicEmail': publicEmail,
    'skills': skills,
    'cardTitle': cardTitle,
    'cardSubtitle': cardSubtitle,
    'cardStyle': cardStyle,
    'showCardOnCover': showCardOnCover,
    'coverPreset': coverPreset,
    'coverScrim': coverScrim,
    'coverPath': coverPath,
    'avatarPath': avatarPath,
    'socialLinks': socialLinks.map((link) => link.toJson()).toList(),
    'photos': photos.map((photo) => photo.toJson()).toList(),
  };
}
