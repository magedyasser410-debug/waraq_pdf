import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/models/conversion_options.dart';
import 'docx_parser.dart';
import 'file_management_service.dart';

/// Renders parsed Word (.docx) documents into multi-page PDFs completely offline,
/// with full Arabic RTL shaping using bundled TrueType fonts.
class WordToPdfService {
  WordToPdfService({
    DocxParser? parser,
    FileManagementService? fileService,
  })  : _parser = parser ?? const DocxParser(),
        _fileService = fileService ?? FileManagementService();

  final DocxParser _parser;
  final FileManagementService _fileService;

  pw.Font? _plexRegular;
  pw.Font? _plexBold;
  pw.Font? _amiriRegular;
  pw.Font? _amiriBold;

  /// Parses a .docx file for inspection/preview before conversion.
  Future<DocxDocument> parseFile(String filePath) async {
    final lower = filePath.toLowerCase();
    if (lower.endsWith('.doc') && !lower.endsWith('.docx')) {
      throw const FormatException(
        'صيغة Word القديمة (.doc) غير مدعومة للتحويل المباشر بدون إنترنت.\n'
        'افتح الملف في Word واحفظه بصيغة .docx ثم أعد المحاولة.',
      );
    }
    final bytes = await File(filePath).readAsBytes();
    return _parser.parse(bytes);
  }

  Future<({pw.Font regular, pw.Font bold})> _loadFonts(
    WordPdfFontStyle style,
  ) async {
    if (style == WordPdfFontStyle.classicNaskh) {
      _amiriRegular ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
      );
      _amiriBold ??= pw.Font.ttf(
        await rootBundle.load('assets/fonts/Amiri-Bold.ttf'),
      );
      return (regular: _amiriRegular!, bold: _amiriBold!);
    }

    _plexRegular ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
    );
    _plexBold ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'),
    );
    return (regular: _plexRegular!, bold: _plexBold!);
  }

  /// Converts a parsed [DocxDocument] into a saved PDF file.
  Future<ConversionResult> convertDocumentToPdf({
    required DocxDocument doc,
    required WordToPdfOptions options,
  }) async {
    final fonts = await _loadFonts(options.fontStyle);
    final baseFormat = options.pageSize == ConversionPageSize.letter
        ? PdfPageFormat.letter
        : PdfPageFormat.a4;
    final pageFormat = options.orientation == ConversionOrientation.landscape
        ? baseFormat.landscape
        : baseFormat.portrait;
    final defaultIsRtl = switch (options.directionMode) {
      WordTextDirectionMode.rtl => true,
      WordTextDirectionMode.ltr => false,
      WordTextDirectionMode.auto => doc.containsArabic,
    };

    final pdf = pw.Document(
      title: options.outputName,
      creator: 'ورق PDF',
      theme: pw.ThemeData.withFont(
        base: fonts.regular,
        bold: fonts.bold,
        italic: fonts.regular,
        boldItalic: fonts.bold,
      ),
    );

    final sections = _splitIntoPageSections(doc.blocks);
    final availableWidth = pageFormat.width - options.margin.points * 2;
    var estimatedPages = 0;

    for (final sectionBlocks in sections) {
      final widgets = <pw.Widget>[];
      for (final block in sectionBlocks) {
        widgets.addAll(
          _buildBlockWidgets(
            block,
            defaultIsRtl: defaultIsRtl,
            maxImageWidth: availableWidth,
            regularFont: fonts.regular,
            boldFont: fonts.bold,
          ),
        );
      }

      if (widgets.isEmpty) {
        continue;
      }

      estimatedPages++;
      pdf.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(options.margin.points),
          textDirection:
              defaultIsRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
          footer: options.includePageNumbers
              ? (context) => pw.Align(
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      '${context.pageNumber} / ${context.pagesCount}',
                      style: pw.TextStyle(
                        font: fonts.regular,
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                  )
              : null,
          build: (_) => widgets,
        ),
      );
    }

    if (estimatedPages == 0) {
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.all(options.margin.points),
          build: (_) => pw.Center(
            child: pw.Text(
              'مستند فارغ',
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(font: fonts.regular, fontSize: 14),
            ),
          ),
        ),
      );
      estimatedPages = 1;
    }

    final pdfBytes = await pdf.save();
    final outputFile =
        await _fileService.createConvertedOutputFile(options.outputName);
    await outputFile.writeAsBytes(pdfBytes, flush: true);

    return ConversionResult(
      outputPath: outputFile.path,
      fileName: outputFile.uri.pathSegments.last,
      sizeBytes: pdfBytes.length,
      pageCount: pdf.document.pdfPageList.pages.length,
    );
  }

  List<List<DocxBlock>> _splitIntoPageSections(List<DocxBlock> blocks) {
    final sections = <List<DocxBlock>>[];
    var current = <DocxBlock>[];
    for (final block in blocks) {
      if (block is DocxPageBreakBlock) {
        if (current.isNotEmpty) {
          sections.add(current);
          current = <DocxBlock>[];
        }
      } else {
        current.add(block);
      }
    }
    if (current.isNotEmpty) {
      sections.add(current);
    }
    return sections.isEmpty ? [const <DocxBlock>[]] : sections;
  }

  List<pw.Widget> _buildBlockWidgets(
    DocxBlock block, {
    required bool defaultIsRtl,
    required double maxImageWidth,
    required pw.Font regularFont,
    required pw.Font boldFont,
  }) {
    switch (block) {
      case DocxPageBreakBlock():
        return const <pw.Widget>[];
      case DocxParagraphBlock():
        return _buildParagraphWidgets(
          block,
          defaultIsRtl: defaultIsRtl,
          maxImageWidth: maxImageWidth,
          regularFont: regularFont,
          boldFont: boldFont,
        );
      case DocxTableBlock():
        return <pw.Widget>[
          _buildTableWidget(
            block,
            defaultIsRtl: defaultIsRtl,
            regularFont: regularFont,
            boldFont: boldFont,
          ),
          pw.SizedBox(height: 10),
        ];
    }
  }

  List<pw.Widget> _buildParagraphWidgets(
    DocxParagraphBlock paragraph, {
    required bool defaultIsRtl,
    required double maxImageWidth,
    required pw.Font regularFont,
    required pw.Font boldFont,
  }) {
    final result = <pw.Widget>[];
    final text = paragraph.plainText;
    final isRtl = paragraph.isRtl ??
        (DocxParser.hasArabicText(text) ? true : defaultIsRtl);
    final textDirection =
        isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    final baseFontSize = switch (paragraph.headingLevel) {
      0 => 22.0,
      1 => 18.0,
      2 => 15.5,
      3 => 13.5,
      4 => 12.5,
      _ => 11.5,
    };
    final isHeading = paragraph.headingLevel != null;

    if (text.trim().isNotEmpty) {
      final spans = paragraph.runs.map((run) {
        final color = _parseHexColor(run.colorHex) ??
            (isHeading ? const PdfColor.fromInt(0xFF1E293B) : PdfColors.black);
        final bg = _parseHexColor(run.highlightHex);
        return pw.TextSpan(
          text: run.text,
          style: pw.TextStyle(
            font: (run.bold || isHeading) ? boldFont : regularFont,
            fontSize: run.fontSizePt ?? baseFontSize,
            color: color,
            background: bg != null ? pw.BoxDecoration(color: bg) : null,
            decoration: run.underline
                ? pw.TextDecoration.underline
                : pw.TextDecoration.none,
          ),
        );
      }).toList();

      final textAlign = switch (paragraph.alignment) {
        DocxAlignment.center => pw.TextAlign.center,
        DocxAlignment.justify => pw.TextAlign.justify,
        DocxAlignment.end => isRtl ? pw.TextAlign.left : pw.TextAlign.right,
        DocxAlignment.start => isRtl ? pw.TextAlign.right : pw.TextAlign.left,
      };

      final richText = pw.RichText(
        textDirection: textDirection,
        textAlign: textAlign,
        text: pw.TextSpan(children: spans),
      );

      final content = paragraph.isListItem
          ? _wrapListItem(
              richText: richText,
              isRtl: isRtl,
              isOrdered: paragraph.isOrderedList,
              orderIndex: paragraph.listOrderIndex,
              level: paragraph.listLevel,
              font: regularFont,
              fontSize: baseFontSize,
            )
          : richText;

      result.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(
            top: isHeading
                ? (paragraph.spaceBeforePt > 0 ? paragraph.spaceBeforePt : 10)
                : paragraph.spaceBeforePt,
            bottom: isHeading
                ? (paragraph.spaceAfterPt > 0 ? paragraph.spaceAfterPt : 6)
                : paragraph.spaceAfterPt,
          ),
          child: content,
        ),
      );
    }

    for (final embedded in paragraph.inlineImages) {
      final imageWidget = _buildEmbeddedImage(embedded, maxImageWidth);
      if (imageWidget != null) {
        result.add(
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 6),
            child: pw.Center(child: imageWidget),
          ),
        );
      }
    }

    return result;
  }

  pw.Widget _wrapListItem({
    required pw.Widget richText,
    required bool isRtl,
    required bool isOrdered,
    required int orderIndex,
    required int level,
    required pw.Font font,
    required double fontSize,
  }) {
    final indent = (level * 16.0).clamp(0.0, 48.0);
    final marker = isOrdered ? '$orderIndex.' : '•';
    final markerWidget = pw.SizedBox(
      width: 18,
      child: pw.Text(
        marker,
        style: pw.TextStyle(font: font, fontSize: fontSize),
        textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      ),
    );
    return pw.Padding(
      padding: pw.EdgeInsets.only(
        right: isRtl ? indent : 0,
        left: isRtl ? 0 : indent,
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: isRtl
            ? <pw.Widget>[pw.Expanded(child: richText), pw.SizedBox(width: 4), markerWidget]
            : <pw.Widget>[markerWidget, pw.SizedBox(width: 4), pw.Expanded(child: richText)],
      ),
    );
  }

  pw.Widget? _buildEmbeddedImage(
    DocxEmbeddedImage embedded,
    double maxWidth,
  ) {
    try {
      final decoded = img.decodeImage(embedded.bytes);
      if (decoded == null) return null;
      final normalized = Uint8List.fromList(img.encodePng(decoded));
      final pdfImage = pw.MemoryImage(normalized);
      var targetWidth = embedded.widthPt ?? decoded.width.toDouble();
      if (targetWidth > maxWidth) {
        targetWidth = maxWidth;
      }
      return pw.Image(
        pdfImage,
        width: targetWidth,
        fit: pw.BoxFit.contain,
      );
    } catch (_) {
      return null;
    }
  }

  pw.Widget _buildTableWidget(
    DocxTableBlock table, {
    required bool defaultIsRtl,
    required pw.Font regularFont,
    required pw.Font boldFont,
  }) {
    final maxCols = table.rows.fold<int>(
      0,
      (prev, row) => row.cells.length > prev ? row.cells.length : prev,
    );
    if (maxCols == 0) return pw.SizedBox();

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
      children: table.rows.map((row) {
        final effectiveCells = table.isRtl ? row.cells.reversed.toList() : row.cells;
        return pw.TableRow(
          children: effectiveCells.map((cell) {
            final fillColor = _parseHexColor(cell.fillHex);
            return pw.Container(
              padding: const pw.EdgeInsets.all(6),
              color: fillColor,
              child: pw.Column(
                crossAxisAlignment: (table.isRtl || defaultIsRtl)
                    ? pw.CrossAxisAlignment.end
                    : pw.CrossAxisAlignment.start,
                children: cell.paragraphs
                    .expand(
                      (p) => _buildParagraphWidgets(
                        p,
                        defaultIsRtl: table.isRtl || defaultIsRtl,
                        maxImageWidth: 200,
                        regularFont: regularFont,
                        boldFont: boldFont,
                      ),
                    )
                    .toList(),
              ),
            );
          }).toList(),
        );
      }).toList(),
    );
  }

  PdfColor? _parseHexColor(String? hex) {
    if (hex == null || hex.length != 6) return null;
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return null;
    return PdfColor.fromInt(0xFF000000 | parsed);
  }
}
