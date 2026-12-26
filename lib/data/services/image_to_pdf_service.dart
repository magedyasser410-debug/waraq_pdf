import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/models/conversion_options.dart';
import 'file_management_service.dart';

/// Converts one or more local image files into a multi-page PDF document.
class ImageToPdfService {
  ImageToPdfService({FileManagementService? fileService})
      : _fileService = fileService ?? FileManagementService();

  final FileManagementService _fileService;

  Future<ConversionResult> convertImagesToPdf({
    required List<SelectedImageItem> images,
    required ImageToPdfOptions options,
    void Function(int current, int total)? onProgress,
  }) async {
    if (images.isEmpty) {
      throw ArgumentError('يجب اختيار صورة واحدة على الأقل للتحويل.');
    }

    final document = pw.Document(
      title: options.outputName,
      creator: 'ورق PDF',
    );

    for (var i = 0; i < images.length; i++) {
      onProgress?.call(i + 1, images.length);
      final item = images[i];
      final rawBytes = await File(item.path).readAsBytes();
      final processed = _prepareImageBytes(
        rawBytes,
        rotationQuarterTurns: item.rotationQuarterTurns,
      );

      final pdfImage = pw.MemoryImage(processed.bytes);
      final pageFormat = _resolvePageFormat(
        options: options,
        imageWidth: processed.width.toDouble(),
        imageHeight: processed.height.toDouble(),
      );

      document.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(options.margin.points),
          build: (_) {
            return pw.Center(
              child: pw.Image(
                pdfImage,
                fit: options.pageSize == ConversionPageSize.fitImage
                    ? pw.BoxFit.fill
                    : pw.BoxFit.contain,
              ),
            );
          },
        ),
      );
    }

    final pdfBytes = await document.save();
    final outputFile =
        await _fileService.createConvertedOutputFile(options.outputName);
    await outputFile.writeAsBytes(pdfBytes, flush: true);

    return ConversionResult(
      outputPath: outputFile.path,
      fileName: outputFile.uri.pathSegments.last,
      sizeBytes: pdfBytes.length,
      pageCount: images.length,
    );
  }

  _ProcessedImage _prepareImageBytes(
    Uint8List rawBytes, {
    required int rotationQuarterTurns,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const FormatException('تعذر قراءة إحدى الصور المختارة.');
    }

    // Apply EXIF orientation automatically and user rotation.
    var processed = img.bakeOrientation(decoded);
    final turns = rotationQuarterTurns & 3;
    if (turns != 0) {
      processed = img.copyRotate(processed, angle: turns * 90);
    }

    // Limit extreme camera resolutions to keep PDF file sizes reasonable.
    const maxDimension = 2200;
    if (processed.width > maxDimension || processed.height > maxDimension) {
      processed = processed.width >= processed.height
          ? img.copyResize(processed, width: maxDimension)
          : img.copyResize(processed, height: maxDimension);
    }

    final encoded = Uint8List.fromList(img.encodeJpg(processed, quality: 88));
    return _ProcessedImage(
      bytes: encoded,
      width: processed.width,
      height: processed.height,
    );
  }

  PdfPageFormat _resolvePageFormat({
    required ImageToPdfOptions options,
    required double imageWidth,
    required double imageHeight,
  }) {
    if (options.pageSize == ConversionPageSize.fitImage) {
      final margin = options.margin.points;
      return PdfPageFormat(
        imageWidth + margin * 2,
        imageHeight + margin * 2,
      );
    }

    final base = options.pageSize.baseFormat;
    return options.orientation == ConversionOrientation.landscape
        ? base.landscape
        : base.portrait;
  }
}

class _ProcessedImage {
  const _ProcessedImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}
