import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/annotation_repository.dart';
import '../../../../data/repositories/document_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../domain/models/app_settings.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../../../domain/models/reading_mode.dart';

enum FilesFilter {
  all,
  favorites,
  converted;

  String get labelAr {
    return switch (this) {
      FilesFilter.all => 'الكل',
      FilesFilter.favorites => 'المفضلة',
      FilesFilter.converted => 'محوّلة',
    };
  }
}

/// Manages local library documents, filtering, search, and app settings.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this._documentRepository,
    required this._annotationRepository,
    required this._settingsRepository,
    required this._fileService,
  });

  final DocumentRepository _documentRepository;
  final AnnotationRepository _annotationRepository;
  final SettingsRepository _settingsRepository;
  final FileManagementService _fileService;

  List<PdfDocumentRecord> _documents = const <PdfDocumentRecord>[];
  List<PdfDocumentRecord> get documents => _documents;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  FilesFilter _filter = FilesFilter.all;
  FilesFilter get filter => _filter;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  int _annotatedDocsCount = 0;
  int get annotatedDocsCount => _annotatedDocsCount;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  int get convertedCount => _documents.where((d) => d.isConverted).length;

  List<PdfDocumentRecord> get filteredDocuments {
    final query = _searchQuery.trim().toLowerCase();
    return _documents.where((doc) {
      final matchesFilter = switch (_filter) {
        FilesFilter.all => true,
        FilesFilter.favorites => doc.isFavorite,
        FilesFilter.converted => doc.isConverted,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return doc.name.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      _settings = await _settingsRepository.loadSettings();
      _documents = await _documentRepository.getDocuments();
      try {
        _annotatedDocsCount =
            await _annotationRepository.countAnnotatedDocuments();
      } catch (_) {
        _annotatedDocsCount = 0;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshLibrary() async {
    _documents = await _documentRepository.getDocuments();
    try {
      _annotatedDocsCount =
          await _annotationRepository.countAnnotatedDocuments();
    } catch (_) {
      _annotatedDocsCount = 0;
    }
    notifyListeners();
  }

  void setFilter(FilesFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<PdfDocumentRecord?> pickAndImportPdf() async {
    final picked = await _fileService.pickPdfFile();
    if (picked == null || picked.path == null) return null;
    final record = await _documentRepository.addOrOpenFile(
      sourcePath: picked.path!,
      displayName: picked.name,
      sourceType: DocumentSourceType.opened,
      copyToLibrary: true,
    );
    await refreshLibrary();
    return record;
  }

  Future<void> toggleFavorite(String id) async {
    await _documentRepository.toggleFavorite(id);
    await refreshLibrary();
  }

  Future<void> removeDocument(String id) async {
    await _documentRepository.removeRecord(id);
    await _annotationRepository.deleteForDocument(id);
    await refreshLibrary();
  }

  Future<void> shareDocument(PdfDocumentRecord record) {
    return _fileService.shareFile(record.path, title: record.name);
  }

  Future<void> clearHistory() async {
    await _documentRepository.clearHistory();
    await refreshLibrary();
  }

  Future<void> clearAllAnnotations() async {
    await _annotationRepository.clearAllAnnotations();
    await refreshLibrary();
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    _settings = await _settingsRepository.saveSettings(
      _settings.copyWith(themeMode: mode),
    );
    notifyListeners();
  }

  Future<void> updateDefaultReadingMode(ReadingMode mode) async {
    _settings = await _settingsRepository.saveSettings(
      _settings.copyWith(defaultReadingMode: mode),
    );
    notifyListeners();
  }

  Future<void> updateDefaultScrollDirection(Axis direction) async {
    _settings = await _settingsRepository.saveSettings(
      _settings.copyWith(defaultScrollDirection: direction),
    );
    notifyListeners();
  }

  Future<void> updateRememberLastPage(bool value) async {
    _settings = await _settingsRepository.saveSettings(
      _settings.copyWith(rememberLastPage: value),
    );
    notifyListeners();
  }
}
