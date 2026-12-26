import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Handles local file picking, safe local library storage, and sharing.
class FileManagementService {
  FileManagementService({ImagePicker? imagePicker})
      : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  Future<Directory> libraryDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'library'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> convertedDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docsDir.path, 'converted'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Picks a single PDF file from device storage.
  Future<PlatformFile?> pickPdfFile() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'اختر ملف PDF',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return files.isEmpty ? null : files.first;
  }

  /// Picks a single Word file (.docx / .doc) from device storage.
  Future<PlatformFile?> pickWordFile() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'اختر ملف Word',
      type: FileType.custom,
      allowedExtensions: const ['docx', 'doc'],
    );
    return files.isEmpty ? null : files.first;
  }

  /// Picks multiple images from gallery.
  Future<List<XFile>> pickImagesFromGallery() async {
    return _imagePicker.pickMultiImage(imageQuality: 92);
  }

  /// Captures a single document photo using the device camera.
  Future<XFile?> pickImageFromCamera() async {
    return _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
  }

  /// Copies a picked file into the app's local library directory so it remains
  /// accessible across app restarts without temporary cache eviction.
  Future<File> ensurePersistentCopy({
    required String sourcePath,
    required String displayName,
    String? idSuffix,
  }) async {
    final dir = await libraryDirectory();
    final sanitized = sanitizeFileName(
      p.basenameWithoutExtension(displayName),
    );
    final ext = p.extension(displayName).isNotEmpty
        ? p.extension(displayName).toLowerCase()
        : '.pdf';
    final suffix = idSuffix != null ? '_$idSuffix' : '';
    final targetPath = p.join(dir.path, '$sanitized$suffix$ext');

    if (p.normalize(sourcePath) == p.normalize(targetPath)) {
      return File(sourcePath);
    }

    final targetFile = File(targetPath);
    if (await targetFile.exists()) {
      return targetFile;
    }

    return File(sourcePath).copy(targetPath);
  }

  /// Builds a safe, non-colliding PDF output path in the converted directory.
  Future<File> createConvertedOutputFile(String desiredName) async {
    final dir = await convertedDirectory();
    final cleanBase = sanitizeFileName(
      desiredName.toLowerCase().endsWith('.pdf')
          ? desiredName.substring(0, desiredName.length - 4)
          : desiredName,
    );
    final baseName = cleanBase.isEmpty ? 'document' : cleanBase;
    var candidate = File(p.join(dir.path, '$baseName.pdf'));
    var counter = 1;
    while (await candidate.exists()) {
      candidate = File(p.join(dir.path, '${baseName}_$counter.pdf'));
      counter++;
    }
    return candidate;
  }

  /// Shares a local file via the platform share sheet.
  Future<void> shareFile(String filePath, {String? title}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(filePath)],
        title: title,
      ),
    );
  }

  /// Removes illegal filename characters while preserving Arabic & Latin letters.
  static String sanitizeFileName(String raw) {
    final trimmed = raw.trim();
    final cleaned = trimmed.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
    return cleaned.isEmpty ? 'document' : cleaned;
  }
}
