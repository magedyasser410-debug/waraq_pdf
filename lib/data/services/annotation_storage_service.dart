import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/page_annotation.dart';

/// Stores per-document strokes, highlights, and sticky notes locally as JSON.
class AnnotationStorageService {
  const AnnotationStorageService();

  Future<Directory> _annotationsDir() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'annotations'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _keyForDocument(String documentIdOrPath) {
    final bytes = utf8.encode(documentIdOrPath);
    return sha1.convert(bytes).toString();
  }

  Future<File> _fileFor(String documentKey) async {
    final dir = await _annotationsDir();
    return File(p.join(dir.path, '${_keyForDocument(documentKey)}.json'));
  }

  Future<Map<int, PageAnnotations>> loadAnnotations(String documentKey) async {
    try {
      final file = await _fileFor(documentKey);
      if (!await file.exists()) return <int, PageAnnotations>{};
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return <int, PageAnnotations>{};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, PageAnnotations>{};
      for (final entry in decoded.entries) {
        final pageNumber = int.tryParse(entry.key);
        if (pageNumber == null) continue;
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          final page = PageAnnotations.fromJson(value);
          if (!page.isEmpty) {
            result[pageNumber] = page;
          }
        }
      }
      return result;
    } catch (_) {
      return <int, PageAnnotations>{};
    }
  }

  Future<void> saveAnnotations(
    String documentKey,
    Map<int, PageAnnotations> annotationsByPage,
  ) async {
    final file = await _fileFor(documentKey);
    final payload = <String, dynamic>{};
    for (final entry in annotationsByPage.entries) {
      if (!entry.value.isEmpty) {
        payload[entry.key.toString()] = entry.value.toJson();
      }
    }
    if (payload.isEmpty) {
      if (await file.exists()) {
        await file.delete();
      }
      return;
    }
    await file.writeAsString(jsonEncode(payload));
  }

  Future<void> deleteAnnotations(String documentKey) async {
    final file = await _fileFor(documentKey);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<int> countAnnotationFiles() async {
    final dir = await _annotationsDir();
    final entries = await dir.list().toList();
    return entries.whereType<File>().length;
  }

  Future<void> clearAll() async {
    final dir = await _annotationsDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
