import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waraq_pdf/data/services/file_management_service.dart';
import 'package:waraq_pdf/domain/models/app_settings.dart';
import 'package:waraq_pdf/domain/models/page_annotation.dart';
import 'package:waraq_pdf/domain/models/pdf_document_record.dart';
import 'package:waraq_pdf/domain/models/reading_mode.dart';
import 'package:waraq_pdf/ui/core/utils/formatters.dart';

void main() {
  group('Domain models serialization', () {
    test('PdfDocumentRecord encodes and decodes list round-trip', () {
      final now = DateTime(2026, 12, 26, 10, 30);
      final record = PdfDocumentRecord(
        id: 'doc-1',
        path: '/storage/report.pdf',
        name: 'تقرير.pdf',
        sizeBytes: 204800,
        lastOpenedAt: now,
        lastPage: 4,
        pageCount: 12,
        isFavorite: true,
        sourceType: DocumentSourceType.convertedFromWord,
        bookmarks: const <int>[2, 5, 9],
        rotationTurns: 1,
      );

      final encoded = PdfDocumentRecord.encodeList(<PdfDocumentRecord>[record]);
      final decoded = PdfDocumentRecord.decodeList(encoded);

      expect(decoded, hasLength(1));
      final item = decoded.first;
      expect(item.id, equals('doc-1'));
      expect(item.name, equals('تقرير.pdf'));
      expect(item.isFavorite, isTrue);
      expect(item.isConverted, isTrue);
      expect(item.sourceType, equals(DocumentSourceType.convertedFromWord));
      expect(item.bookmarks, equals(<int>[2, 5, 9]));
      expect(item.rotationTurns, equals(1));
    });

    test('PageAnnotations round-trip preserves strokes and sticky notes', () {
      final page = PageAnnotations(
        strokes: const <AnnotationStroke>[
          AnnotationStroke(
            id: 's1',
            type: StrokeType.highlighter,
            colorValue: 0xFFFACC15,
            strokeWidthFraction: 0.025,
            opacity: 0.36,
            points: <NormalizedPoint>[
              NormalizedPoint(0.1, 0.2),
              NormalizedPoint(0.6, 0.22),
            ],
          ),
        ],
        notes: <StickyNoteAnnotation>[
          StickyNoteAnnotation(
            id: 'n1',
            position: const NormalizedPoint(0.4, 0.5),
            text: 'نقطة مهمة للمراجعة',
            colorValue: 0xFFF59E0B,
            updatedAt: DateTime(2026, 12, 26),
          ),
        ],
      );

      final restored = PageAnnotations.fromJson(page.toJson());
      expect(restored.strokes, hasLength(1));
      expect(restored.strokes.first.type, equals(StrokeType.highlighter));
      expect(restored.notes, hasLength(1));
      expect(restored.notes.first.text, equals('نقطة مهمة للمراجعة'));
    });

    test('AppSettings round-trip preserves theme and reading defaults', () {
      const settings = AppSettings(
        themeMode: ThemeMode.dark,
        defaultReadingMode: ReadingMode.sepia,
        defaultScrollDirection: Axis.horizontal,
        rememberLastPage: false,
      );

      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.themeMode, equals(ThemeMode.dark));
      expect(restored.defaultReadingMode, equals(ReadingMode.sepia));
      expect(restored.defaultScrollDirection, equals(Axis.horizontal));
      expect(restored.rememberLastPage, isFalse);
    });
  });

  group('Formatters and filename sanitization', () {
    test('formats Arabic file sizes accurately', () {
      expect(Formatters.fileSize(0), equals('0 بايت'));
      expect(Formatters.fileSize(512), equals('512 بايت'));
      expect(Formatters.fileSize(2048), equals('2.0 ك.ب'));
      expect(Formatters.fileSize(3 * 1024 * 1024), equals('3.0 م.ب'));
    });

    test('sanitizes illegal characters while keeping Arabic text', () {
      expect(
        FileManagementService.sanitizeFileName('ملف: تجريبي/جديد*'),
        equals('ملف_ تجريبي_جديد_'),
      );
    });
  });
}
