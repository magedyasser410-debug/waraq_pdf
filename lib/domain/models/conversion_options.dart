import 'package:pdf/pdf.dart';

/// Page size options for PDF conversion.
enum ConversionPageSize {
  a4,
  letter,
  fitImage;

  String get labelAr {
    return switch (this) {
      ConversionPageSize.a4 => 'A4',
      ConversionPageSize.letter => 'Letter',
      ConversionPageSize.fitImage => 'حجم الصورة',
    };
  }

  PdfPageFormat get baseFormat {
    return switch (this) {
      ConversionPageSize.a4 => PdfPageFormat.a4,
      ConversionPageSize.letter => PdfPageFormat.letter,
      ConversionPageSize.fitImage => PdfPageFormat.a4,
    };
  }
}

/// Orientation options for generated PDFs.
enum ConversionOrientation {
  portrait,
  landscape;

  String get labelAr {
    return switch (this) {
      ConversionOrientation.portrait => 'عمودي',
      ConversionOrientation.landscape => 'أفقي',
    };
  }
}

/// Margin presets for converted PDFs.
enum ConversionMargin {
  none(0),
  small(16),
  normal(36);

  const ConversionMargin(this.points);
  final double points;

  String get labelAr {
    return switch (this) {
      ConversionMargin.none => 'بدون',
      ConversionMargin.small => 'صغير',
      ConversionMargin.normal => 'عادي',
    };
  }
}

/// Font style choice for Word -> PDF conversion.
enum WordPdfFontStyle {
  modernSans,
  classicNaskh;

  String get labelAr {
    return switch (this) {
      WordPdfFontStyle.modernSans => 'خط عصري (IBM Plex)',
      WordPdfFontStyle.classicNaskh => 'خط رسمي (Amiri)',
    };
  }
}

/// Text direction mode for Word -> PDF conversion.
enum WordTextDirectionMode {
  auto,
  rtl,
  ltr;

  String get labelAr {
    return switch (this) {
      WordTextDirectionMode.auto => 'تلقائي',
      WordTextDirectionMode.rtl => 'من اليمين لليسار',
      WordTextDirectionMode.ltr => 'من اليسار لليمين',
    };
  }
}

/// Selected image item in the Images -> PDF converter.
class SelectedImageItem {
  const SelectedImageItem({
    required this.id,
    required this.path,
    required this.name,
    this.rotationQuarterTurns = 0,
  });

  final String id;
  final String path;
  final String name;
  final int rotationQuarterTurns;

  SelectedImageItem copyWith({int? rotationQuarterTurns}) {
    return SelectedImageItem(
      id: id,
      path: path,
      name: name,
      rotationQuarterTurns: (rotationQuarterTurns ?? this.rotationQuarterTurns) & 3,
    );
  }
}

/// Options for converting images to PDF.
class ImageToPdfOptions {
  const ImageToPdfOptions({
    required this.outputName,
    this.pageSize = ConversionPageSize.a4,
    this.orientation = ConversionOrientation.portrait,
    this.margin = ConversionMargin.small,
  });

  final String outputName;
  final ConversionPageSize pageSize;
  final ConversionOrientation orientation;
  final ConversionMargin margin;
}

/// Options for converting a Word (.docx) document to PDF.
class WordToPdfOptions {
  const WordToPdfOptions({
    required this.outputName,
    this.pageSize = ConversionPageSize.a4,
    this.orientation = ConversionOrientation.portrait,
    this.margin = ConversionMargin.normal,
    this.fontStyle = WordPdfFontStyle.modernSans,
    this.directionMode = WordTextDirectionMode.auto,
    this.includePageNumbers = true,
  });

  final String outputName;
  final ConversionPageSize pageSize;
  final ConversionOrientation orientation;
  final ConversionMargin margin;
  final WordPdfFontStyle fontStyle;
  final WordTextDirectionMode directionMode;
  final bool includePageNumbers;
}

/// Outcome of a local PDF conversion.
class ConversionResult {
  const ConversionResult({
    required this.outputPath,
    required this.fileName,
    required this.sizeBytes,
    required this.pageCount,
  });

  final String outputPath;
  final String fileName;
  final int sizeBytes;
  final int pageCount;
}
