import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

/// Reading modes for comfortable PDF viewing.
enum ReadingMode {
  light,
  sepia,
  dark,
  grayscale;

  String get labelAr {
    return switch (this) {
      ReadingMode.light => 'عادي',
      ReadingMode.sepia => 'سيبيا',
      ReadingMode.dark => 'ليلي',
      ReadingMode.grayscale => 'رمادي',
    };
  }

  String get descriptionAr {
    return switch (this) {
      ReadingMode.light => 'ألوان المستند الأصلية',
      ReadingMode.sepia => 'إضاءة ورقية دافئة مريحة للعين',
      ReadingMode.dark => 'خلفية داكنة مع الحفاظ على وضوح الصور',
      ReadingMode.grayscale => 'أبيض وأسود عالي التباين',
    };
  }

  /// Background color displayed behind PDF pages in the viewer.
  Color get viewerBackgroundColor {
    return switch (this) {
      ReadingMode.light => const Color(0xFFEAE7E1),
      ReadingMode.sepia => const Color(0xFFE2D3B8),
      ReadingMode.dark => const Color(0xFF14161B),
      ReadingMode.grayscale => const Color(0xFFDADADA),
    };
  }

  /// Native PDFium dark mode setting when enabled.
  PdfDarkModeSettings? get pdfDarkModeSettings {
    if (this == ReadingMode.dark) {
      return const PdfDarkModeSettings(
        excludeImages: true,
        preserveVectorArtwork: true,
      );
    }
    return null;
  }

  /// Color filter applied directly to rendered PDF page images.
  ColorFilter? get pageImageColorFilter {
    return switch (this) {
      ReadingMode.light || ReadingMode.dark => null,
      ReadingMode.sepia => const ColorFilter.matrix(<double>[
          0.95, 0.05, 0.02, 0, 12,
          0.04, 0.88, 0.04, 0, 4,
          0.02, 0.04, 0.72, 0, -10,
          0,    0,    0,    1, 0,
        ]),
      ReadingMode.grayscale => const ColorFilter.matrix(<double>[
          0.299, 0.587, 0.114, 0, 0,
          0.299, 0.587, 0.114, 0, 0,
          0.299, 0.587, 0.114, 0, 0,
          0,     0,     0,     1, 0,
        ]),
    };
  }

  static ReadingMode fromName(String? name) {
    return ReadingMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => ReadingMode.light,
    );
  }
}
