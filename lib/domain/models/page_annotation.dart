/// Active interactive tool in the PDF reader.
enum AnnotationTool {
  pan,
  pen,
  highlighter,
  note,
  eraser;

  String get labelAr {
    return switch (this) {
      AnnotationTool.pan => 'تصفح',
      AnnotationTool.pen => 'قلم',
      AnnotationTool.highlighter => 'تظليل',
      AnnotationTool.note => 'ملاحظة',
      AnnotationTool.eraser => 'ممحاة',
    };
  }
}

/// Normalized (0..1 relative to page width/height) point coordinate.
class NormalizedPoint {
  const NormalizedPoint(this.x, this.y);

  final double x;
  final double y;

  Map<String, dynamic> toJson() => <String, dynamic>{'x': x, 'y': y};

  factory NormalizedPoint.fromJson(Map<String, dynamic> json) {
    return NormalizedPoint(
      (json['x'] as num).toDouble(),
      (json['y'] as num).toDouble(),
    );
  }
}

/// Type of drawn stroke.
enum StrokeType { pen, highlighter }

/// A freehand pen or highlighter stroke drawn on a PDF page.
class AnnotationStroke {
  const AnnotationStroke({
    required this.id,
    required this.type,
    required this.colorValue,
    required this.strokeWidthFraction,
    required this.points,
    this.opacity = 1.0,
  });

  final String id;
  final StrokeType type;
  final int colorValue;

  /// Stroke width expressed as a fraction of the page width for zoom invariance.
  final double strokeWidthFraction;
  final List<NormalizedPoint> points;
  final double opacity;

  AnnotationStroke copyWith({
    List<NormalizedPoint>? points,
  }) {
    return AnnotationStroke(
      id: id,
      type: type,
      colorValue: colorValue,
      strokeWidthFraction: strokeWidthFraction,
      points: points ?? this.points,
      opacity: opacity,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'type': type.name,
      'colorValue': colorValue,
      'strokeWidthFraction': strokeWidthFraction,
      'opacity': opacity,
      'points': points.map((p) => p.toJson()).toList(),
    };
  }

  factory AnnotationStroke.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String?;
    final rawPoints = json['points'] as List<dynamic>? ?? const [];
    return AnnotationStroke(
      id: json['id'] as String,
      type: typeName == StrokeType.highlighter.name
          ? StrokeType.highlighter
          : StrokeType.pen,
      colorValue: (json['colorValue'] as num).toInt(),
      strokeWidthFraction: (json['strokeWidthFraction'] as num).toDouble(),
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      points: rawPoints
          .whereType<Map<String, dynamic>>()
          .map(NormalizedPoint.fromJson)
          .toList(),
    );
  }
}

/// A pinned text note attached to a normalized location on a PDF page.
class StickyNoteAnnotation {
  const StickyNoteAnnotation({
    required this.id,
    required this.position,
    required this.text,
    required this.colorValue,
    required this.updatedAt,
  });

  final String id;
  final NormalizedPoint position;
  final String text;
  final int colorValue;
  final DateTime updatedAt;

  StickyNoteAnnotation copyWith({
    NormalizedPoint? position,
    String? text,
    int? colorValue,
    DateTime? updatedAt,
  }) {
    return StickyNoteAnnotation(
      id: id,
      position: position ?? this.position,
      text: text ?? this.text,
      colorValue: colorValue ?? this.colorValue,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'position': position.toJson(),
      'text': text,
      'colorValue': colorValue,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory StickyNoteAnnotation.fromJson(Map<String, dynamic> json) {
    return StickyNoteAnnotation(
      id: json['id'] as String,
      position:
          NormalizedPoint.fromJson(json['position'] as Map<String, dynamic>),
      text: json['text'] as String? ?? '',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFF59E0B,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// All strokes and sticky notes belonging to a single page (1-indexed).
class PageAnnotations {
  const PageAnnotations({
    this.strokes = const <AnnotationStroke>[],
    this.notes = const <StickyNoteAnnotation>[],
  });

  final List<AnnotationStroke> strokes;
  final List<StickyNoteAnnotation> notes;

  bool get isEmpty => strokes.isEmpty && notes.isEmpty;

  PageAnnotations copyWith({
    List<AnnotationStroke>? strokes,
    List<StickyNoteAnnotation>? notes,
  }) {
    return PageAnnotations(
      strokes: strokes ?? this.strokes,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'strokes': strokes.map((s) => s.toJson()).toList(),
      'notes': notes.map((n) => n.toJson()).toList(),
    };
  }

  factory PageAnnotations.fromJson(Map<String, dynamic> json) {
    final rawStrokes = json['strokes'] as List<dynamic>? ?? const [];
    final rawNotes = json['notes'] as List<dynamic>? ?? const [];
    return PageAnnotations(
      strokes: rawStrokes
          .whereType<Map<String, dynamic>>()
          .map(AnnotationStroke.fromJson)
          .toList(),
      notes: rawNotes
          .whereType<Map<String, dynamic>>()
          .map(StickyNoteAnnotation.fromJson)
          .toList(),
    );
  }
}
