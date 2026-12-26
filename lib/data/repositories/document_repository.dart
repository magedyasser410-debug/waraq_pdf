import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/pdf_document_record.dart';
import '../services/file_management_service.dart';
import '../services/local_storage_service.dart';

/// Repository managing the local PDF library, favorites, bookmarks, and history.
class DocumentRepository {
  DocumentRepository({
    LocalStorageService? storageService,
    FileManagementService? fileService,
  })  : _storageService = storageService ?? const LocalStorageService(),
        _fileService = fileService ?? FileManagementService();

  final LocalStorageService _storageService;
  final FileManagementService _fileService;
  final Uuid _uuid = const Uuid();

  List<PdfDocumentRecord>? _cache;

  Future<List<PdfDocumentRecord>> getDocuments() async {
    if (_cache != null) return List<PdfDocumentRecord>.unmodifiable(_cache!);
    final raw = await _storageService.readDocumentsJson();
    if (raw == null || raw.isEmpty) {
      _cache = <PdfDocumentRecord>[];
      return const <PdfDocumentRecord>[];
    }
    try {
      final decoded = PdfDocumentRecord.decodeList(raw);
      decoded.sort((a, b) => b.lastOpenedAt.compareTo(a.lastOpenedAt));
      _cache = decoded;
      return List<PdfDocumentRecord>.unmodifiable(_cache!);
    } catch (_) {
      _cache = <PdfDocumentRecord>[];
      return const <PdfDocumentRecord>[];
    }
  }

  Future<PdfDocumentRecord> addOrOpenFile({
    required String sourcePath,
    String? displayName,
    DocumentSourceType sourceType = DocumentSourceType.opened,
    int pageCount = 0,
    bool copyToLibrary = true,
  }) async {
    final docs = List<PdfDocumentRecord>.from(await getDocuments());
    final resolvedName = displayName?.trim().isNotEmpty == true
        ? displayName!.trim()
        : p.basename(sourcePath);

    final effectiveFile = copyToLibrary
        ? await _fileService.ensurePersistentCopy(
            sourcePath: sourcePath,
            displayName: resolvedName,
            idSuffix: _uuid.v4().substring(0, 6),
          )
        : File(sourcePath);

    final sizeBytes = await effectiveFile.exists() ? await effectiveFile.length() : 0;
    final existingIndex = docs.indexWhere((d) => d.path == effectiveFile.path);
    final now = DateTime.now();

    final PdfDocumentRecord record;
    if (existingIndex >= 0) {
      final current = docs.removeAt(existingIndex);
      record = current.copyWith(
        lastOpenedAt: now,
        sizeBytes: sizeBytes > 0 ? sizeBytes : current.sizeBytes,
        pageCount: pageCount > 0 ? pageCount : current.pageCount,
      );
    } else {
      record = PdfDocumentRecord(
        id: _uuid.v4(),
        path: effectiveFile.path,
        name: resolvedName,
        sizeBytes: sizeBytes,
        lastOpenedAt: now,
        pageCount: pageCount,
        sourceType: sourceType,
      );
    }

    docs.insert(0, record);
    await _persist(docs);
    return record;
  }

  Future<PdfDocumentRecord> updateRecord(PdfDocumentRecord updated) async {
    final docs = List<PdfDocumentRecord>.from(await getDocuments());
    final idx = docs.indexWhere((d) => d.id == updated.id);
    if (idx >= 0) {
      docs[idx] = updated;
    } else {
      docs.insert(0, updated);
    }
    docs.sort((a, b) => b.lastOpenedAt.compareTo(a.lastOpenedAt));
    await _persist(docs);
    return updated;
  }

  Future<void> toggleFavorite(String id) async {
    final docs = List<PdfDocumentRecord>.from(await getDocuments());
    final idx = docs.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    docs[idx] = docs[idx].copyWith(isFavorite: !docs[idx].isFavorite);
    await _persist(docs);
  }

  Future<void> removeRecord(String id, {bool deleteLocalFile = false}) async {
    final docs = List<PdfDocumentRecord>.from(await getDocuments());
    final idx = docs.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    final removed = docs.removeAt(idx);
    await _persist(docs);
    if (deleteLocalFile) {
      final file = File(removed.path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> clearHistory() async {
    await _persist(<PdfDocumentRecord>[]);
  }

  Future<void> _persist(List<PdfDocumentRecord> docs) async {
    _cache = docs;
    await _storageService.writeDocumentsJson(PdfDocumentRecord.encodeList(docs));
  }
}
