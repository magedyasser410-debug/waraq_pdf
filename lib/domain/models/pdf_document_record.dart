import 'dart:convert';

/// Origin type of a PDF record in the local library.
enum DocumentSourceType {
  opened,
  convertedFromImages,
  convertedFromWord,
  annotatedExport;

  String get labelAr {
    return switch (this) {
      DocumentSourceType.opened => 'ملف PDF',
      DocumentSourceType.convertedFromImages => 'محوّل من صور',
      DocumentSourceType.convertedFromWord => 'محوّل من Word',
      DocumentSourceType.annotatedExport => 'نسخة بملاحظات',
    };
  }

  static DocumentSourceType fromName(String? value) {
    return DocumentSourceType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DocumentSourceType.opened,
    );
  }
}

/// Metadata record for a PDF file saved in the local recent files library.
class PdfDocumentRecord {
  const PdfDocumentRecord({
    required this.id,
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.lastOpenedAt,
    this.lastPage = 1,
    this.pageCount = 0,
    this.isFavorite = false,
    this.sourceType = DocumentSourceType.opened,
    this.bookmarks = const <int>[],
    this.rotationTurns = 0,
  });

  final String id;
  final String path;
  final String name;
  final int sizeBytes;
  final DateTime lastOpenedAt;
  final int lastPage;
  final int pageCount;
  final bool isFavorite;
  final DocumentSourceType sourceType;
  final List<int> bookmarks;

  /// Saved clockwise quarter turns (0..3) applied when viewing the document.
  final int rotationTurns;

  bool get isConverted => sourceType != DocumentSourceType.opened;

  PdfDocumentRecord copyWith({
    String? id,
    String? path,
    String? name,
    int? sizeBytes,
    DateTime? lastOpenedAt,
    int? lastPage,
    int? pageCount,
    bool? isFavorite,
    DocumentSourceType? sourceType,
    List<int>? bookmarks,
    int? rotationTurns,
  }) {
    return PdfDocumentRecord(
      id: id ?? this.id,
      path: path ?? this.path,
      name: name ?? this.name,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      lastPage: lastPage ?? this.lastPage,
      pageCount: pageCount ?? this.pageCount,
      isFavorite: isFavorite ?? this.isFavorite,
      sourceType: sourceType ?? this.sourceType,
      bookmarks: bookmarks ?? this.bookmarks,
      rotationTurns: (rotationTurns ?? this.rotationTurns) & 3,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'path': path,
      'name': name,
      'sizeBytes': sizeBytes,
      'lastOpenedAt': lastOpenedAt.toIso8601String(),
      'lastPage': lastPage,
      'pageCount': pageCount,
      'isFavorite': isFavorite,
      'sourceType': sourceType.name,
      'bookmarks': bookmarks,
      'rotationTurns': rotationTurns,
    };
  }

  factory PdfDocumentRecord.fromJson(Map<String, dynamic> json) {
    final rawBookmarks = json['bookmarks'] as List<dynamic>? ?? const [];
    return PdfDocumentRecord(
      id: json['id'] as String,
      path: json['path'] as String,
      name: json['name'] as String,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      lastOpenedAt: DateTime.tryParse(json['lastOpenedAt'] as String? ?? '') ??
          DateTime.now(),
      lastPage: (json['lastPage'] as num?)?.toInt() ?? 1,
      pageCount: (json['pageCount'] as num?)?.toInt() ?? 0,
      isFavorite: json['isFavorite'] as bool? ?? false,
      sourceType: DocumentSourceType.fromName(json['sourceType'] as String?),
      bookmarks: rawBookmarks.map((e) => (e as num).toInt()).toList()..sort(),
      rotationTurns: ((json['rotationTurns'] as num?)?.toInt() ?? 0) & 3,
    );
  }

  static String encodeList(List<PdfDocumentRecord> records) =>
      jsonEncode(records.map((r) => r.toJson()).toList());

  static List<PdfDocumentRecord> decodeList(String source) {
    final raw = jsonDecode(source) as List<dynamic>;
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PdfDocumentRecord.fromJson)
        .toList();
  }
}
