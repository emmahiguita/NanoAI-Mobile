/// Modelos de anotaciones y progreso persistente por libro en Biblioteca.
///
/// **QUÉ HACE:**
/// Define citas subrayadas/notas personales (`BookAnnotation`) y el estado completo
/// de avance por libro (`BookStudyRecord`: última página, total, marcadores y citas).
///
/// **POR QUÉ EXISTE:**
/// Separa el estado persistente del libro respecto a los presets visuales (`< 100` líneas).
library;

/// Subrayado o nota personal del lector anclada a una página específica (base 1).
final class BookAnnotation {
  const BookAnnotation({
    required this.id,
    required this.page,
    required this.quote,
    this.note = '',
    required this.createdAtIso,
  });

  final String id;
  final int page;
  final String quote;
  final String note;
  final String createdAtIso;

  Map<String, dynamic> toJson() => {
    'id': id,
    'page': page,
    'quote': quote,
    'note': note,
    'createdAtIso': createdAtIso,
  };

  factory BookAnnotation.fromJson(Map<String, dynamic> json) => BookAnnotation(
    id: json['id']?.toString() ?? '',
    page: (json['page'] as num?)?.toInt() ?? 1,
    quote: json['quote']?.toString() ?? '',
    note: json['note']?.toString() ?? '',
    createdAtIso: json['createdAtIso']?.toString() ?? '',
  );
}

/// Estado persistente de estudio de un libro (progreso, marcadores y anotaciones).
final class BookStudyRecord {
  const BookStudyRecord({
    this.lastPage = 1,
    this.totalPages = 1,
    this.bookmarks = const [],
    this.annotations = const [],
    this.updatedAtIso = '',
  });

  final int lastPage;
  final int totalPages;
  final List<int> bookmarks;
  final List<BookAnnotation> annotations;
  final String updatedAtIso;

  double get progressRatio => totalPages <= 1 ? 1.0 : (lastPage / totalPages).clamp(0.0, 1.0);

  BookStudyRecord copyWith({
    int? lastPage,
    int? totalPages,
    List<int>? bookmarks,
    List<BookAnnotation>? annotations,
    String? updatedAtIso,
  }) => BookStudyRecord(
    lastPage: lastPage ?? this.lastPage,
    totalPages: totalPages ?? this.totalPages,
    bookmarks: bookmarks ?? this.bookmarks,
    annotations: annotations ?? this.annotations,
    updatedAtIso: updatedAtIso ?? this.updatedAtIso,
  );

  Map<String, dynamic> toJson() => {
    'lastPage': lastPage,
    'totalPages': totalPages,
    'bookmarks': bookmarks,
    'annotations': [for (final a in annotations) a.toJson()],
    'updatedAtIso': updatedAtIso,
  };

  factory BookStudyRecord.fromJson(Map<String, dynamic> json) {
    final rawMarks = (json['bookmarks'] as List?)?.whereType<num>().map((e) => e.toInt()).toList() ?? const [];
    final rawNotes = (json['annotations'] as List?)
            ?.whereType<Map>()
            .map((e) => BookAnnotation.fromJson(Map<String, dynamic>.from(e)))
            .toList() ??
        const [];
    return BookStudyRecord(
      lastPage: (json['lastPage'] as num?)?.toInt() ?? 1,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      bookmarks: rawMarks,
      annotations: rawNotes,
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
    );
  }
}
