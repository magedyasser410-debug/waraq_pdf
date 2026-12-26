import '../../domain/models/page_annotation.dart';
import '../services/annotation_storage_service.dart';

/// Repository managing per-document drawing, highlighting, and sticky note annotations.
class AnnotationRepository {
  AnnotationRepository({AnnotationStorageService? storageService})
      : _storageService = storageService ?? const AnnotationStorageService();

  final AnnotationStorageService _storageService;

  Future<Map<int, PageAnnotations>> loadForDocument(String documentKey) {
    return _storageService.loadAnnotations(documentKey);
  }

  Future<void> saveForDocument(
    String documentKey,
    Map<int, PageAnnotations> annotationsByPage,
  ) {
    return _storageService.saveAnnotations(documentKey, annotationsByPage);
  }

  Future<void> deleteForDocument(String documentKey) {
    return _storageService.deleteAnnotations(documentKey);
  }

  Future<int> countAnnotatedDocuments() {
    return _storageService.countAnnotationFiles();
  }

  Future<void> clearAllAnnotations() {
    return _storageService.clearAll();
  }
}
