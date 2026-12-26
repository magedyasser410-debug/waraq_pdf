import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waraq_pdf/data/services/docx_parser.dart';

Uint8List _buildSampleDocx({
  required String documentXml,
  String? stylesXml,
  String? numberingXml,
}) {
  final archive = Archive();
  void addXml(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addXml('word/document.xml', documentXml);
  if (stylesXml != null) {
    addXml('word/styles.xml', stylesXml);
  }
  if (numberingXml != null) {
    addXml('word/numbering.xml', numberingXml);
  }

  final encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(encoded);
}

void main() {
  const parser = DocxParser();

  group('DocxParser', () {
    test('extracts Arabic headings, runs, lists, table, and page breaks', () {
      const stylesXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:style w:type="paragraph" w:styleId="Heading1">
    <w:name w:val="heading 1"/>
  </w:style>
</w:styles>
''';

      const numberingXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:abstractNum w:abstractNumId="1">
    <w:lvl w:ilvl="0">
      <w:numFmt w:val="decimal"/>
    </w:lvl>
  </w:abstractNum>
  <w:num w:numId="10">
    <w:abstractNumId w:val="1"/>
  </w:num>
</w:numbering>
''';

      const documentXml = '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr>
        <w:pStyle w:val="Heading1"/>
        <w:bidi/>
      </w:pPr>
      <w:r>
        <w:t>تقرير المشروع السنوي</w:t>
      </w:r>
    </w:p>
    <w:p>
      <w:pPr><w:bidi/></w:pPr>
      <w:r>
        <w:rPr><w:b/><w:color w:val="B91C1C"/></w:rPr>
        <w:t>مقدمة: </w:t>
      </w:r>
      <w:r>
        <w:rPr><w:u w:val="single"/></w:rPr>
        <w:t>هذا نص عربي للتجربة.</w:t>
      </w:r>
    </w:p>
    <w:p>
      <w:pPr>
        <w:numPr><w:ilvl w:val="0"/><w:numId w:val="10"/></w:numPr>
        <w:bidi/>
      </w:pPr>
      <w:r><w:t>أول بند</w:t></w:r>
    </w:p>
    <w:p>
      <w:pPr>
        <w:numPr><w:ilvl w:val="0"/><w:numId w:val="10"/></w:numPr>
        <w:bidi/>
      </w:pPr>
      <w:r><w:t>ثاني بند</w:t></w:r>
    </w:p>
    <w:p>
      <w:r><w:br w:type="page"/></w:r>
    </w:p>
    <w:tbl>
      <w:tblPr><w:bidiVisual/></w:tblPr>
      <w:tr>
        <w:tc>
          <w:tcPr><w:shd w:fill="E2E8F0"/></w:tcPr>
          <w:p><w:r><w:t>العمود الأول</w:t></w:r></w:p>
        </w:tc>
        <w:tc>
          <w:p><w:r><w:t>القيمة</w:t></w:r></w:p>
        </w:tc>
      </w:tr>
    </w:tbl>
  </w:body>
</w:document>
''';

      final bytes = _buildSampleDocx(
        documentXml: documentXml,
        stylesXml: stylesXml,
        numberingXml: numberingXml,
      );
      final doc = parser.parse(bytes);
      final summary = doc.summary;

      expect(doc.containsArabic, isTrue);
      expect(summary.headings, equals(1));
      expect(summary.paragraphs, equals(1));
      expect(summary.listItems, equals(2));
      expect(summary.tables, equals(1));

      final heading = doc.blocks[0] as DocxParagraphBlock;
      expect(heading.headingLevel, equals(1));
      expect(heading.isRtl, isTrue);
      expect(heading.plainText, equals('تقرير المشروع السنوي'));

      final intro = doc.blocks[1] as DocxParagraphBlock;
      expect(intro.runs[0].bold, isTrue);
      expect(intro.runs[0].colorHex, equals('B91C1C'));
      expect(intro.runs[1].underline, isTrue);

      final item1 = doc.blocks[2] as DocxParagraphBlock;
      final item2 = doc.blocks[3] as DocxParagraphBlock;
      expect(item1.isOrderedList, isTrue);
      expect(item1.listOrderIndex, equals(1));
      expect(item2.listOrderIndex, equals(2));

      expect(doc.blocks.any((b) => b is DocxPageBreakBlock), isTrue);

      final table = doc.blocks.whereType<DocxTableBlock>().first;
      expect(table.isRtl, isTrue);
      expect(table.rows.first.cells.first.fillHex, equals('E2E8F0'));
    });

    test('throws FormatException when word/document.xml is missing', () {
      final archive = Archive();
      final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
      expect(() => parser.parse(bytes), throwsFormatException);
    });
  });
}
