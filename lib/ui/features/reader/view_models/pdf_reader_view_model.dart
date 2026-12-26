import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../../../../data/repositories/annotation_repository.dart';
import '../../../../data/repositories/document_repository.dart';
import '../../../../domain/models/page_annotation.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../../../domain/models/reading_mode.dart';

/// State and command logic for the PDF reader screen.
class PdfReaderViewModel extends ChangeNotifier {
  PdfReaderViewModel({
    required this._record,
    required this._documentRepository,
    required this._annotationRepository,
    required ReadingMode initialReadingMode,
    required Axis initialScrollDirection,
  })  : _readingMode = initialReadingMode,
        _scrollDirection = initialScrollDirection;

  final DocumentRepository _documentRepository;
  final AnnotationRepository _annotationRepository;
  final Uuid _uuid = const Uuid();

  PdfDocumentRecord _record;
  PdfDocumentRecord get record => _record;

  ReadingMode _readingMode;
  ReadingMode get readingMode => _readingMode;

  Axis _scrollDirection;
  Axis get scrollDirection => _scrollDirection;

  int _currentPage = 1;
  int get currentPage => _currentPage;

  int _pageCount = 0;
  int get pageCount => _pageCount;

  bool _isSearchVisible = false;
  bool get isSearchVisible => _isSearchVisible;

  bool _isAnnotationMode = false;
  bool get isAnnotationMode => _isAnnotationMode;

  bool _showChrome = true;
  bool get showChrome => _showChrome;

  AnnotationTool _activeTool = AnnotationTool.pen;
  AnnotationTool get activeTool => _activeTool;

  int _penColorValue = 0xFFB91C1C;
  int get penColorValue => _penColorValue;

  int _highlighterColorValue = 0xFFFACC15;
  int get highlighterColorValue => _highlighterColorValue;

  int _noteColorValue = 0xFFF59E0B;
  int get noteColorValue => _noteColorValue;

  double _penWidthFraction = 0.0045;
  double get penWidthFraction => _penWidthFraction;

  double _highlighterWidthFraction = 0.028;
  double get highlighterWidthFraction => _highlighterWidthFraction;

  Map<int, PageAnnotations> _annotations = <int, PageAnnotations>{};
  Map<int, PageAnnotations> get annotations => _annotations;

  final List<_AnnotationUndoEntry> _undoStack = <_AnnotationUndoEntry>[];
  bool get canUndo => _undoStack.isNotEmpty;

  bool get hasAnyAnnotations =>
      _annotations.values.any((page) => !page.isEmpty);

  bool get isCurrentPageBookmarked => _record.bookmarks.contains(_currentPage);

  AnnotationTool get effectiveTool =>
      _isAnnotationMode ? _activeTool : AnnotationTool.pan;

  int get activeColorValue => switch (_activeTool) {
        AnnotationTool.highlighter => _highlighterColorValue,
        AnnotationTool.note => _noteColorValue,
        _ => _penColorValue,
      };

  double get activeWidthFraction =>
      _activeTool == AnnotationTool.highlighter
          ? _highlighterWidthFraction
          : _penWidthFraction;

  PageAnnotations annotationsForPage(int pageNumber) =>
      _annotations[pageNumber] ?? const PageAnnotations();

  Future<void> initialize() async {
    _currentPage = _record.lastPage > 0 ? _record.lastPage : 1;
    _pageCount = _record.pageCount;
    _annotations = await _annotationRepository.loadForDocument(_record.id);
    notifyListeners();
  }

  void toggleChrome() {
    if (_isAnnotationMode || _isSearchVisible) return;
    _showChrome = !_showChrome;
    notifyListeners();
  }

  void setReadingMode(ReadingMode mode) {
    if (_readingMode == mode) return;
    _readingMode = mode;
    notifyListeners();
  }

  void setScrollDirection(Axis direction) {
    if (_scrollDirection == direction) return;
    _scrollDirection = direction;
    notifyListeners();
  }

  void setSearchVisible(bool visible) {
    if (_isSearchVisible == visible) return;
    _isSearchVisible = visible;
    if (visible) {
      _isAnnotationMode = false;
      _showChrome = true;
    }
    notifyListeners();
  }

  void toggleAnnotationMode() {
    _isAnnotationMode = !_isAnnotationMode;
    if (_isAnnotationMode) {
      _isSearchVisible = false;
      _showChrome = true;
      if (_activeTool == AnnotationTool.pan) {
        _activeTool = AnnotationTool.pen;
      }
    }
    notifyListeners();
  }

  void setActiveTool(AnnotationTool tool) {
    _activeTool = tool;
    notifyListeners();
  }

  void setActiveColor(int colorValue) {
    switch (_activeTool) {
      case AnnotationTool.highlighter:
        _highlighterColorValue = colorValue;
      case AnnotationTool.note:
        _noteColorValue = colorValue;
      default:
        _penColorValue = colorValue;
    }
    notifyListeners();
  }

  void setActiveWidthFraction(double widthFraction) {
    if (_activeTool == AnnotationTool.highlighter) {
      _highlighterWidthFraction = widthFraction;
    } else {
      _penWidthFraction = widthFraction;
    }
    notifyListeners();
  }

  Future<void> onDocumentReady(int pageCount) async {
    _pageCount = pageCount;
    if (_record.pageCount != pageCount) {
      _record = await _documentRepository.updateRecord(
        _record.copyWith(pageCount: pageCount, lastOpenedAt: DateTime.now()),
      );
    }
    notifyListeners();
  }

  Future<void> onPageChanged(int? pageNumber) async {
    if (pageNumber == null || pageNumber == _currentPage) return;
    _currentPage = pageNumber;
    notifyListeners();
    _record = await _documentRepository.updateRecord(
      _record.copyWith(
        lastPage: pageNumber,
        pageCount: _pageCount > 0 ? _pageCount : _record.pageCount,
        lastOpenedAt: DateTime.now(),
      ),
    );
  }

  Future<void> toggleBookmark([int? targetPage]) async {
    final page = targetPage ?? _currentPage;
    final bookmarks = List<int>.from(_record.bookmarks);
    if (bookmarks.contains(page)) {
      bookmarks.remove(page);
    } else {
      bookmarks.add(page);
      bookmarks.sort();
    }
    _record = await _documentRepository.updateRecord(
      _record.copyWith(bookmarks: bookmarks),
    );
    notifyListeners();
  }

  Future<void> toggleFavorite() async {
    _record = await _documentRepository.updateRecord(
      _record.copyWith(isFavorite: !_record.isFavorite),
    );
    notifyListeners();
  }

  Future<void> updateRotationTurns(int quarterTurnsDelta) async {
    _record = await _documentRepository.updateRecord(
      _record.copyWith(
        rotationTurns: (_record.rotationTurns + quarterTurnsDelta) & 3,
      ),
    );
    notifyListeners();
  }

  Future<void> addStroke({
    required int pageNumber,
    required StrokeType type,
    required List<NormalizedPoint> points,
  }) async {
    if (points.length < 2) return;
    final existing = annotationsForPage(pageNumber);
    _pushUndo(pageNumber, existing);

    final stroke = AnnotationStroke(
      id: _uuid.v4(),
      type: type,
      colorValue: type == StrokeType.highlighter
          ? _highlighterColorValue
          : _penColorValue,
      strokeWidthFraction: type == StrokeType.highlighter
          ? _highlighterWidthFraction
          : _penWidthFraction,
      opacity: type == StrokeType.highlighter ? 0.36 : 1.0,
      points: points,
    );

    _annotations[pageNumber] = existing.copyWith(
      strokes: <AnnotationStroke>[...existing.strokes, stroke],
    );
    notifyListeners();
    await _saveAnnotations();
  }

  Future<void> eraseStrokeNear({
    required int pageNumber,
    required NormalizedPoint point,
  }) async {
    final existing = annotationsForPage(pageNumber);
    if (existing.strokes.isEmpty) return;

    final remaining = <AnnotationStroke>[];
    var removedAny = false;
    const hitRadiusSq = 0.032 * 0.032;

    for (final stroke in existing.strokes) {
      final hit = stroke.points.any((pt) {
        final dx = pt.x - point.x;
        final dy = pt.y - point.y;
        return dx * dx + dy * dy <= hitRadiusSq;
      });
      if (hit) {
        removedAny = true;
      } else {
        remaining.add(stroke);
      }
    }

    if (!removedAny) return;
    _pushUndo(pageNumber, existing);
    _annotations[pageNumber] = existing.copyWith(strokes: remaining);
    notifyListeners();
    await _saveAnnotations();
  }

  Future<void> addOrUpdateNote({
    required int pageNumber,
    required NormalizedPoint position,
    required String text,
    String? existingNoteId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final existing = annotationsForPage(pageNumber);
    _pushUndo(pageNumber, existing);

    final notes = List<StickyNoteAnnotation>.from(existing.notes);
    if (existingNoteId != null) {
      final idx = notes.indexWhere((n) => n.id == existingNoteId);
      if (idx >= 0) {
        notes[idx] = notes[idx].copyWith(
          text: trimmed,
          colorValue: _noteColorValue,
          updatedAt: DateTime.now(),
        );
      }
    } else {
      notes.add(
        StickyNoteAnnotation(
          id: _uuid.v4(),
          position: position,
          text: trimmed,
          colorValue: _noteColorValue,
          updatedAt: DateTime.now(),
        ),
      );
    }

    _annotations[pageNumber] = existing.copyWith(notes: notes);
    notifyListeners();
    await _saveAnnotations();
  }

  Future<void> deleteNote({
    required int pageNumber,
    required String noteId,
  }) async {
    final existing = annotationsForPage(pageNumber);
    if (existing.notes.isEmpty) return;
    _pushUndo(pageNumber, existing);
    _annotations[pageNumber] = existing.copyWith(
      notes: existing.notes.where((n) => n.id != noteId).toList(),
    );
    notifyListeners();
    await _saveAnnotations();
  }

  Future<void> undoLastAnnotation() async {
    if (_undoStack.isEmpty) return;
    final entry = _undoStack.removeLast();
    if (entry.previous.isEmpty) {
      _annotations.remove(entry.pageNumber);
    } else {
      _annotations[entry.pageNumber] = entry.previous;
    }
    notifyListeners();
    await _saveAnnotations();
  }

  Future<void> clearPageAnnotations(int pageNumber) async {
    final existing = annotationsForPage(pageNumber);
    if (existing.isEmpty) return;
    _pushUndo(pageNumber, existing);
    _annotations.remove(pageNumber);
    notifyListeners();
    await _saveAnnotations();
  }

  void _pushUndo(int pageNumber, PageAnnotations previous) {
    _undoStack.add(_AnnotationUndoEntry(pageNumber: pageNumber, previous: previous));
    if (_undoStack.length > 40) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> _saveAnnotations() {
    return _annotationRepository.saveForDocument(_record.id, _annotations);
  }
}

class _AnnotationUndoEntry {
  const _AnnotationUndoEntry({
    required this.pageNumber,
    required this.previous,
  });

  final int pageNumber;
  final PageAnnotations previous;
}
