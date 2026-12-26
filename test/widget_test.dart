import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraq_pdf/app.dart';
import 'package:waraq_pdf/data/repositories/annotation_repository.dart';

class _FakeAnnotationRepository extends AnnotationRepository {
  @override
  Future<int> countAnnotatedDocuments() async => 0;

  @override
  Future<void> clearAllAnnotations() async {}
}

void main() {
  testWidgets('WaraqPdfApp renders Arabic RTL tabs and navigation', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(
      WaraqPdfApp(annotationRepository: _FakeAnnotationRepository()),
    );
    await tester.pumpAndSettle();

    // Verify RTL directionality
    final directionality = tester.widget<Directionality>(
      find.byType(Directionality).first,
    );
    expect(directionality.textDirection, equals(TextDirection.rtl));

    // Files tab content
    expect(find.text('ورق PDF'), findsOneWidget);
    expect(find.text('فتح PDF'), findsOneWidget);
    expect(find.text('صور ← PDF'), findsOneWidget);
    expect(find.text('Word ← PDF'), findsOneWidget);
    expect(find.text('مكتبتك فارغة حالياً'), findsOneWidget);

    // Navigate to Converter tab
    await tester.tap(find.text('التحويل'));
    await tester.pumpAndSettle();
    expect(find.text('أدوات التحويل إلى PDF'), findsOneWidget);
    expect(find.text('تحويل الصور إلى PDF'), findsOneWidget);
    expect(find.text('تحويل Word إلى PDF'), findsOneWidget);

    // Navigate to Settings tab
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('المظهر'), findsOneWidget);
    expect(find.text('إعدادات القراءة الافتراضية'), findsOneWidget);
    expect(find.text('البيانات والخصوصية'), findsOneWidget);
  });
}
