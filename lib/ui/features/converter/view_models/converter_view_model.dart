import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../../data/repositories/document_repository.dart';
import '../../../../data/services/docx_parser.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../data/services/image_to_pdf_service.dart';
import '../../../../data/services/word_to_pdf_service.dart';
import '../../../../domain/models/conversion_options.dart';
import '../../../../domain/models/pdf_document_record.dart';

/// Shared ViewModel logic for Images -> PDF and Word (.docx) -> PDF converters.
class ConverterViewModel extends ChangeNotifier {
  ConverterViewModel({
    required this._documentRepository,
    required this._fileService,
    ImageToPdfService? imageToPdfService,
    WordToPdfService? wordToPdfService,
  })  : _imageToPdfService =
            imageToPdfService ?? ImageToPdfService(fileService: _fileService),
        _wordToPdfService =
            wordToPdfService ?? WordToPdfService(fileService: _fileService);

  final DocumentRepository _documentRepository;
  final FileManagementService _fileService;
  final ImageToPdfService _imageToPdfService;
  final WordToPdfService _wordToPdfService;
  final Uuid _uuid = const Uuid();

  // Common state
  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // Images -> PDF state
  final List<SelectedImageItem> _selectedImages = <SelectedImageItem>[];
  List<SelectedImageItem> get selectedImages =>
      List<SelectedImageItem>.unmodifiable(_selectedImages);

  // Word -> PDF state
  String? _wordFilePath;
  String? get wordFilePath => _wordFilePath;

  String? _wordFileName;
  String? get wordFileName => _wordFileName;

  int _wordFileSizeBytes = 0;
  int get wordFileSizeBytes => _wordFileSizeBytes;

  DocxDocument? _parsedWordDoc;
  DocxDocument? get parsedWordDoc => _parsedWordDoc;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> pickImagesFromGallery() async {
    _errorMessage = null;
    try {
      final files = await _fileService.pickImagesFromGallery();
      if (files.isEmpty) return;
      for (final file in files) {
        _selectedImages.add(
          SelectedImageItem(
            id: _uuid.v4(),
            path: file.path,
            name: file.name,
          ),
        );
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = 'تعذر اختيار الصور: $e';
      notifyListeners();
    }
  }

  Future<void> captureImageFromCamera() async {
    _errorMessage = null;
    try {
      final file = await _fileService.pickImageFromCamera();
      if (file == null) return;
      _selectedImages.add(
        SelectedImageItem(
          id: _uuid.v4(),
          path: file.path,
          name: file.name,
        ),
      );
      notifyListeners();
    } catch (e) {
      _errorMessage = 'تعذر تشغيل الكاميرا: $e';
      notifyListeners();
    }
  }

  void rotateImage(int index) {
    if (index < 0 || index >= _selectedImages.length) return;
    final current = _selectedImages[index];
    _selectedImages[index] = current.copyWith(
      rotationQuarterTurns: current.rotationQuarterTurns + 1,
    );
    notifyListeners();
  }

  void removeImage(int index) {
    if (index < 0 || index >= _selectedImages.length) return;
    _selectedImages.removeAt(index);
    notifyListeners();
  }

  void reorderImages(int oldIndex, int newIndex) {
    final item = _selectedImages.removeAt(oldIndex);
    _selectedImages.insert(newIndex, item);
    notifyListeners();
  }

  void clearSelectedImages() {
    _selectedImages.clear();
    notifyListeners();
  }

  Future<PdfDocumentRecord?> convertImagesToPdf(
    ImageToPdfOptions options,
  ) async {
    if (_selectedImages.isEmpty) {
      _errorMessage = 'اختر صورة واحدة على الأقل أولاً.';
      notifyListeners();
      return null;
    }

    _isBusy = true;
    _errorMessage = null;
    _statusMessage = 'جاري تجهيز الصور...';
    notifyListeners();

    try {
      final result = await _imageToPdfService.convertImagesToPdf(
        images: _selectedImages,
        options: options,
        onProgress: (current, total) {
          _statusMessage = 'جاري تحويل الصورة $current من $total...';
          notifyListeners();
        },
      );

      final record = await _documentRepository.addOrOpenFile(
        sourcePath: result.outputPath,
        displayName: result.fileName,
        sourceType: DocumentSourceType.convertedFromImages,
        pageCount: result.pageCount,
        copyToLibrary: false,
      );
      return record;
    } catch (e) {
      _errorMessage = 'فشل تحويل الصور إلى PDF: $e';
      return null;
    } finally {
      _isBusy = false;
      _statusMessage = null;
      notifyListeners();
    }
  }

  Future<void> pickAndParseWordFile() async {
    _errorMessage = null;
    try {
      final picked = await _fileService.pickWordFile();
      if (picked == null || picked.path == null) return;

      _isBusy = true;
      _statusMessage = 'جاري قراءة ملف Word...';
      notifyListeners();

      final filePath = picked.path!;
      final file = File(filePath);
      final sizeBytes = await file.exists() ? await file.length() : 0;
      final parsed = await _wordToPdfService.parseFile(filePath);

      _wordFilePath = filePath;
      _wordFileName = picked.name.isNotEmpty ? picked.name : p.basename(filePath);
      _wordFileSizeBytes = sizeBytes;
      _parsedWordDoc = parsed;
    } on FormatException catch (e) {
      _parsedWordDoc = null;
      _wordFilePath = null;
      _wordFileName = null;
      _wordFileSizeBytes = 0;
      _errorMessage = e.message;
    } catch (e) {
      _parsedWordDoc = null;
      _errorMessage = 'تعذر قراءة ملف Word: $e';
    } finally {
      _isBusy = false;
      _statusMessage = null;
      notifyListeners();
    }
  }

  void clearWordFile() {
    _wordFilePath = null;
    _wordFileName = null;
    _wordFileSizeBytes = 0;
    _parsedWordDoc = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<PdfDocumentRecord?> convertWordToPdf(WordToPdfOptions options) async {
    final doc = _parsedWordDoc;
    if (doc == null) {
      _errorMessage = 'اختر ملف Word بصيغة .docx أولاً.';
      notifyListeners();
      return null;
    }

    _isBusy = true;
    _errorMessage = null;
    _statusMessage = 'جاري إنشاء ملف PDF مع دعم الخط العربي...';
    notifyListeners();

    try {
      final result = await _wordToPdfService.convertDocumentToPdf(
        doc: doc,
        options: options,
      );

      final record = await _documentRepository.addOrOpenFile(
        sourcePath: result.outputPath,
        displayName: result.fileName,
        sourceType: DocumentSourceType.convertedFromWord,
        pageCount: result.pageCount,
        copyToLibrary: false,
      );
      return record;
    } catch (e) {
      _errorMessage = 'فشل تحويل ملف Word إلى PDF: $e';
      return null;
    } finally {
      _isBusy = false;
      _statusMessage = null;
      notifyListeners();
    }
  }
}
