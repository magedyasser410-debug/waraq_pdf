import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Parsed representation of a Word (.docx) document ready for PDF rendering.
class DocxDocument {
  const DocxDocument({
    required this.blocks,
    required this.media,
    required this.containsArabic,
  });

  final List<DocxBlock> blocks;
  final Map<String, Uint8List> media;
  final bool containsArabic;

  DocxDocumentSummary get summary {
    var paragraphs = 0;
    var headings = 0;
    var tables = 0;
    var images = 0;
    var listItems = 0;
    for (final block in blocks) {
      switch (block) {
        case DocxParagraphBlock():
          if (block.headingLevel != null) {
            headings++;
          } else if (block.isListItem) {
            listItems++;
          } else if (block.plainText.trim().isNotEmpty) {
            paragraphs++;
          }
          images += block.inlineImages.length;
        case DocxTableBlock():
          tables++;
        case DocxPageBreakBlock():
          break;
      }
    }
    return DocxDocumentSummary(
      paragraphs: paragraphs,
      headings: headings,
      listItems: listItems,
      tables: tables,
      images: images,
      containsArabic: containsArabic,
    );
  }
}

class DocxDocumentSummary {
  const DocxDocumentSummary({
    required this.paragraphs,
    required this.headings,
    required this.listItems,
    required this.tables,
    required this.images,
    required this.containsArabic,
  });

  final int paragraphs;
  final int headings;
  final int listItems;
  final int tables;
  final int images;
  final bool containsArabic;

  bool get isEmpty =>
      paragraphs == 0 && headings == 0 && listItems == 0 && tables == 0 && images == 0;
}

sealed class DocxBlock {
  const DocxBlock();
}

class DocxPageBreakBlock extends DocxBlock {
  const DocxPageBreakBlock();
}

enum DocxAlignment { start, end, center, justify }

class DocxTextRun {
  const DocxTextRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.fontSizePt,
    this.colorHex,
    this.highlightHex,
    this.isLineBreak = false,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final double? fontSizePt;
  final String? colorHex;
  final String? highlightHex;
  final bool isLineBreak;
}

class DocxEmbeddedImage {
  const DocxEmbeddedImage({
    required this.relationshipId,
    required this.bytes,
    this.widthPt,
    this.heightPt,
  });

  final String relationshipId;
  final Uint8List bytes;
  final double? widthPt;
  final double? heightPt;
}

class DocxParagraphBlock extends DocxBlock {
  const DocxParagraphBlock({
    required this.runs,
    this.inlineImages = const <DocxEmbeddedImage>[],
    this.headingLevel,
    this.alignment = DocxAlignment.start,
    this.isRtl,
    this.isListItem = false,
    this.isOrderedList = false,
    this.listLevel = 0,
    this.listOrderIndex = 1,
    this.spaceBeforePt = 0,
    this.spaceAfterPt = 6,
  });

  final List<DocxTextRun> runs;
  final List<DocxEmbeddedImage> inlineImages;
  final int? headingLevel; // 1..6, 0 for Title
  final DocxAlignment alignment;
  final bool? isRtl;
  final bool isListItem;
  final bool isOrderedList;
  final int listLevel;
  final int listOrderIndex;
  final double spaceBeforePt;
  final double spaceAfterPt;

  String get plainText => runs.map((r) => r.text).join();
}

class DocxTableCell {
  const DocxTableCell({
    required this.paragraphs,
    this.fillHex,
    this.colSpan = 1,
  });

  final List<DocxParagraphBlock> paragraphs;
  final String? fillHex;
  final int colSpan;
}

class DocxTableRow {
  const DocxTableRow({required this.cells});

  final List<DocxTableCell> cells;
}

class DocxTableBlock extends DocxBlock {
  const DocxTableBlock({
    required this.rows,
    this.isRtl = false,
  });

  final List<DocxTableRow> rows;
  final bool isRtl;
}

/// Pure Dart OOXML (.docx) parser for offline Word -> PDF conversion.
class DocxParser {
  const DocxParser();

  static final RegExp _arabicRegex = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );

  static bool hasArabicText(String text) => _arabicRegex.hasMatch(text);

  DocxDocument parse(Uint8List docxBytes) {
    final archive = ZipDecoder().decodeBytes(docxBytes);
    final filesByName = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (file.isFile) {
        filesByName[file.name.replaceAll('\\', '/')] = file;
      }
    }

    final docFile = filesByName['word/document.xml'];
    if (docFile == null) {
      throw const FormatException(
        'ملف Word غير صالح أو تالف. يرجى التأكد أنه بصيغة .docx.',
      );
    }

    final rels = _parseRelationships(filesByName['word/_rels/document.xml.rels']);
    final styles = _parseStyleHeadings(filesByName['word/styles.xml']);
    final orderedNumIds = _parseOrderedNumIds(filesByName['word/numbering.xml']);

    final media = <String, Uint8List>{};
    for (final entry in filesByName.entries) {
      if (entry.key.startsWith('word/media/')) {
        media[entry.key] = entry.value.content;
      }
    }

    final xmlString = _decodeUtf8(docFile);
    final xmlDoc = XmlDocument.parse(xmlString);
    final body = _findChildByLocalName(xmlDoc.rootElement, 'body');
    if (body == null) {
      throw const FormatException('لم يتم العثور على محتوى داخل ملف Word.');
    }

    final blocks = <DocxBlock>[];
    final listCounters = <String, int>{};
    var foundArabic = false;

    for (final child in body.childElements) {
      final local = child.name.local;
      if (local == 'p') {
        final parsed = _parseParagraph(
          child,
          rels: rels,
          media: media,
          styles: styles,
          orderedNumIds: orderedNumIds,
          listCounters: listCounters,
        );
        if (parsed.pageBreakBefore && blocks.isNotEmpty) {
          blocks.add(const DocxPageBreakBlock());
        }
        final text = parsed.paragraph.plainText;
        if (hasArabicText(text)) foundArabic = true;
        blocks.add(parsed.paragraph);
        if (parsed.pageBreakAfter) {
          blocks.add(const DocxPageBreakBlock());
        }
      } else if (local == 'tbl') {
        final table = _parseTable(
          child,
          rels: rels,
          media: media,
          styles: styles,
          orderedNumIds: orderedNumIds,
        );
        for (final row in table.rows) {
          for (final cell in row.cells) {
            for (final p in cell.paragraphs) {
              if (hasArabicText(p.plainText)) foundArabic = true;
            }
          }
        }
        blocks.add(table);
      }
    }

    return DocxDocument(
      blocks: blocks,
      media: media,
      containsArabic: foundArabic,
    );
  }

  String _decodeUtf8(ArchiveFile file) {
    final text = utf8.decode(file.content, allowMalformed: true);
    if (text.startsWith('\uFEFF')) {
      return text.substring(1);
    }
    return text;
  }

  Map<String, String> _parseRelationships(ArchiveFile? relsFile) {
    final map = <String, String>{};
    if (relsFile == null) return map;
    try {
      final doc = XmlDocument.parse(_decodeUtf8(relsFile));
      for (final el in doc.rootElement.childElements) {
        if (el.name.local != 'Relationship') continue;
        final id = el.getAttribute('Id');
        final target = el.getAttribute('Target');
        if (id != null && target != null) {
          final normalized = target.startsWith('/')
              ? target.substring(1)
              : target.startsWith('word/')
                  ? target
                  : 'word/$target';
          map[id] = normalized.replaceAll('\\', '/');
        }
      }
    } catch (_) {
      // Ignore malformed rels gracefully.
    }
    return map;
  }

  Map<String, int> _parseStyleHeadings(ArchiveFile? stylesFile) {
    final headings = <String, int>{};
    if (stylesFile == null) return headings;
    try {
      final doc = XmlDocument.parse(_decodeUtf8(stylesFile));
      for (final style in doc.rootElement.childElements) {
        if (style.name.local != 'style') continue;
        final styleId = _getWAttr(style, 'styleId');
        if (styleId == null) continue;
        final nameEl = _findChildByLocalName(style, 'name');
        final nameVal = (_getWAttr(nameEl, 'val') ?? styleId).toLowerCase();
        final level = _headingLevelFromStyle(nameVal) ??
            _headingLevelFromStyle(styleId.toLowerCase());
        if (level != null) {
          headings[styleId] = level;
        }
      }
    } catch (_) {
      // Ignore malformed styles gracefully.
    }
    return headings;
  }

  int? _headingLevelFromStyle(String lower) {
    if (lower == 'title' || lower == 'عنوان') return 0;
    if (lower == 'subtitle' || lower == 'عنوان فرعي') return 2;
    final match = RegExp(r'heading\s*([1-6])').firstMatch(lower);
    if (match != null) {
      return int.tryParse(match.group(1)!);
    }
    final arMatch = RegExp(r'عنوان\s*([1-6])').firstMatch(lower);
    if (arMatch != null) {
      return int.tryParse(arMatch.group(1)!);
    }
    return null;
  }

  Set<String> _parseOrderedNumIds(ArchiveFile? numberingFile) {
    final ordered = <String>{};
    if (numberingFile == null) return ordered;
    try {
      final doc = XmlDocument.parse(_decodeUtf8(numberingFile));
      final abstractOrdered = <String, bool>{};

      for (final el in doc.rootElement.childElements) {
        if (el.name.local == 'abstractNum') {
          final id = _getWAttr(el, 'abstractNumId');
          if (id == null) continue;
          final lvl = _findChildByLocalName(el, 'lvl');
          final numFmt = _findChildByLocalName(lvl, 'numFmt');
          final fmt = (_getWAttr(numFmt, 'val') ?? '').toLowerCase();
          abstractOrdered[id] = fmt.isNotEmpty && fmt != 'bullet' && fmt != 'none';
        }
      }

      for (final el in doc.rootElement.childElements) {
        if (el.name.local == 'num') {
          final numId = _getWAttr(el, 'numId');
          final absRef = _findChildByLocalName(el, 'abstractNumId');
          final absId = _getWAttr(absRef, 'val');
          if (numId != null && absId != null && abstractOrdered[absId] == true) {
            ordered.add(numId);
          }
        }
      }
    } catch (_) {
      // Fallback to unordered bullets when numbering XML is absent/unusual.
    }
    return ordered;
  }

  _ParsedParagraph _parseParagraph(
    XmlElement pEl, {
    required Map<String, String> rels,
    required Map<String, Uint8List> media,
    required Map<String, int> styles,
    required Set<String> orderedNumIds,
    required Map<String, int> listCounters,
  }) {
    final pPr = _findChildByLocalName(pEl, 'pPr');
    int? headingLevel;
    var alignment = DocxAlignment.start;
    bool? isRtl;
    var isListItem = false;
    var isOrderedList = false;
    var listLevel = 0;
    var listOrderIndex = 1;
    var spaceBeforePt = 0.0;
    var spaceAfterPt = 6.0;
    var pageBreakBefore = false;
    var pageBreakAfter = false;

    if (pPr != null) {
      final pStyle = _findChildByLocalName(pPr, 'pStyle');
      final styleId = _getWAttr(pStyle, 'val');
      if (styleId != null) {
        headingLevel = styles[styleId] ?? _headingLevelFromStyle(styleId.toLowerCase());
      }

      final bidi = _findChildByLocalName(pPr, 'bidi');
      if (bidi != null) {
        final val = _getWAttr(bidi, 'val');
        isRtl = val != '0' && val != 'false';
      }

      final jc = _findChildByLocalName(pPr, 'jc');
      final jcVal = (_getWAttr(jc, 'val') ?? '').toLowerCase();
      alignment = switch (jcVal) {
        'center' => DocxAlignment.center,
        'both' || 'distribute' => DocxAlignment.justify,
        'right' || 'end' => isRtl == true ? DocxAlignment.start : DocxAlignment.end,
        'left' || 'start' => isRtl == true ? DocxAlignment.end : DocxAlignment.start,
        _ => DocxAlignment.start,
      };

      final spacing = _findChildByLocalName(pPr, 'spacing');
      final beforeTwips = double.tryParse(_getWAttr(spacing, 'before') ?? '');
      final afterTwips = double.tryParse(_getWAttr(spacing, 'after') ?? '');
      if (beforeTwips != null) spaceBeforePt = beforeTwips / 20.0;
      if (afterTwips != null) spaceAfterPt = afterTwips / 20.0;

      final pbb = _findChildByLocalName(pPr, 'pageBreakBefore');
      if (pbb != null) {
        final val = _getWAttr(pbb, 'val');
        pageBreakBefore = val != '0' && val != 'false';
      }

      final numPr = _findChildByLocalName(pPr, 'numPr');
      if (numPr != null) {
        isListItem = true;
        final ilvl = _findChildByLocalName(numPr, 'ilvl');
        final numIdEl = _findChildByLocalName(numPr, 'numId');
        listLevel = int.tryParse(_getWAttr(ilvl, 'val') ?? '') ?? 0;
        final numId = _getWAttr(numIdEl, 'val') ?? '';
        isOrderedList = orderedNumIds.contains(numId);
        if (isOrderedList) {
          final key = '$numId:$listLevel';
          final next = (listCounters[key] ?? 0) + 1;
          listCounters[key] = next;
          listOrderIndex = next;
        }
      }
    }

    final runs = <DocxTextRun>[];
    final images = <DocxEmbeddedImage>[];

    void walkRunContainer(XmlElement container) {
      for (final child in container.childElements) {
        final local = child.name.local;
        if (local == 'r') {
          final runResult = _parseRun(child, rels: rels, media: media);
          runs.addAll(runResult.runs);
          images.addAll(runResult.images);
          if (runResult.hasPageBreak) {
            pageBreakAfter = true;
          }
        } else if (local == 'hyperlink' || local == 'sdt' || local == 'sdtContent') {
          walkRunContainer(child);
        }
      }
    }

    walkRunContainer(pEl);

    return _ParsedParagraph(
      paragraph: DocxParagraphBlock(
        runs: runs,
        inlineImages: images,
        headingLevel: headingLevel,
        alignment: alignment,
        isRtl: isRtl,
        isListItem: isListItem,
        isOrderedList: isOrderedList,
        listLevel: listLevel,
        listOrderIndex: listOrderIndex,
        spaceBeforePt: spaceBeforePt,
        spaceAfterPt: spaceAfterPt,
      ),
      pageBreakBefore: pageBreakBefore,
      pageBreakAfter: pageBreakAfter,
    );
  }

  _ParsedRun _parseRun(
    XmlElement rEl, {
    required Map<String, String> rels,
    required Map<String, Uint8List> media,
  }) {
    final rPr = _findChildByLocalName(rEl, 'rPr');
    var bold = false;
    var italic = false;
    var underline = false;
    double? fontSizePt;
    String? colorHex;
    String? highlightHex;

    if (rPr != null) {
      final b = _findChildByLocalName(rPr, 'b');
      if (b != null) {
        final val = _getWAttr(b, 'val');
        bold = val != '0' && val != 'false';
      }
      final i = _findChildByLocalName(rPr, 'i');
      if (i != null) {
        final val = _getWAttr(i, 'val');
        italic = val != '0' && val != 'false';
      }
      final u = _findChildByLocalName(rPr, 'u');
      if (u != null) {
        final val = (_getWAttr(u, 'val') ?? 'single').toLowerCase();
        underline = val != 'none';
      }
      final sz = _findChildByLocalName(rPr, 'sz');
      final szHalfPt = double.tryParse(_getWAttr(sz, 'val') ?? '');
      if (szHalfPt != null && szHalfPt > 0) {
        fontSizePt = szHalfPt / 2.0;
      }
      final color = _findChildByLocalName(rPr, 'color');
      final colorVal = _getWAttr(color, 'val');
      if (colorVal != null && colorVal.length == 6 && colorVal != 'auto') {
        colorHex = colorVal;
      }
      final highlight = _findChildByLocalName(rPr, 'highlight');
      highlightHex = _mapHighlightColor(_getWAttr(highlight, 'val'));
    }

    final runs = <DocxTextRun>[];
    final images = <DocxEmbeddedImage>[];
    var hasPageBreak = false;

    for (final child in rEl.childElements) {
      final local = child.name.local;
      if (local == 't') {
        runs.add(
          DocxTextRun(
            text: child.innerText,
            bold: bold,
            italic: italic,
            underline: underline,
            fontSizePt: fontSizePt,
            colorHex: colorHex,
            highlightHex: highlightHex,
          ),
        );
      } else if (local == 'tab') {
        runs.add(const DocxTextRun(text: '    '));
      } else if (local == 'br') {
        final type = (_getWAttr(child, 'type') ?? '').toLowerCase();
        if (type == 'page') {
          hasPageBreak = true;
        } else {
          runs.add(const DocxTextRun(text: '\n', isLineBreak: true));
        }
      } else if (local == 'drawing' || local == 'pict') {
        final img = _extractImage(child, rels: rels, media: media);
        if (img != null) {
          images.add(img);
        }
      }
    }

    return _ParsedRun(
      runs: runs,
      images: images,
      hasPageBreak: hasPageBreak,
    );
  }

  DocxEmbeddedImage? _extractImage(
    XmlElement drawingEl, {
    required Map<String, String> rels,
    required Map<String, Uint8List> media,
  }) {
    String? rId;
    for (final desc in drawingEl.descendants.whereType<XmlElement>()) {
      if (desc.name.local == 'blip') {
        rId = desc.getAttribute(
              'embed',
              namespaceUri:
                  'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
            ) ??
            _getAnyAttrEndingWith(desc, 'embed');
        if (rId != null) break;
      } else if (desc.name.local == 'imagedata') {
        rId = _getAnyAttrEndingWith(desc, 'id');
        if (rId != null) break;
      }
    }
    if (rId == null) return null;
    final target = rels[rId];
    if (target == null) return null;
    final bytes = media[target];
    if (bytes == null) return null;

    double? widthPt;
    double? heightPt;
    for (final desc in drawingEl.descendants.whereType<XmlElement>()) {
      if (desc.name.local == 'extent') {
        final cx = double.tryParse(desc.getAttribute('cx') ?? '');
        final cy = double.tryParse(desc.getAttribute('cy') ?? '');
        // 1 point = 12700 EMU
        if (cx != null && cx > 0) widthPt = cx / 12700.0;
        if (cy != null && cy > 0) heightPt = cy / 12700.0;
        break;
      }
    }

    return DocxEmbeddedImage(
      relationshipId: rId,
      bytes: bytes,
      widthPt: widthPt,
      heightPt: heightPt,
    );
  }

  DocxTableBlock _parseTable(
    XmlElement tblEl, {
    required Map<String, String> rels,
    required Map<String, Uint8List> media,
    required Map<String, int> styles,
    required Set<String> orderedNumIds,
  }) {
    final tblPr = _findChildByLocalName(tblEl, 'tblPr');
    final bidiVisual = _findChildByLocalName(tblPr, 'bidiVisual');
    final isRtl = bidiVisual != null;
    final rows = <DocxTableRow>[];

    for (final tr in tblEl.childElements) {
      if (tr.name.local != 'tr') continue;
      final cells = <DocxTableCell>[];
      for (final tc in tr.childElements) {
        if (tc.name.local != 'tc') continue;
        final tcPr = _findChildByLocalName(tc, 'tcPr');
        String? fillHex;
        final shd = _findChildByLocalName(tcPr, 'shd');
        final fill = _getWAttr(shd, 'fill');
        if (fill != null && fill.length == 6 && fill.toLowerCase() != 'auto') {
          fillHex = fill;
        }
        final gridSpan = _findChildByLocalName(tcPr, 'gridSpan');
        final colSpan = int.tryParse(_getWAttr(gridSpan, 'val') ?? '') ?? 1;

        final cellParagraphs = <DocxParagraphBlock>[];
        final localCounters = <String, int>{};
        for (final p in tc.childElements) {
          if (p.name.local == 'p') {
            final parsed = _parseParagraph(
              p,
              rels: rels,
              media: media,
              styles: styles,
              orderedNumIds: orderedNumIds,
              listCounters: localCounters,
            );
            cellParagraphs.add(parsed.paragraph);
          }
        }
        cells.add(
          DocxTableCell(
            paragraphs: cellParagraphs,
            fillHex: fillHex,
            colSpan: colSpan,
          ),
        );
      }
      if (cells.isNotEmpty) {
        rows.add(DocxTableRow(cells: cells));
      }
    }

    return DocxTableBlock(rows: rows, isRtl: isRtl);
  }

  XmlElement? _findChildByLocalName(XmlElement? parent, String localName) {
    if (parent == null) return null;
    for (final child in parent.childElements) {
      if (child.name.local == localName) return child;
    }
    return null;
  }

  String? _getWAttr(XmlElement? element, String localName) {
    if (element == null) return null;
    for (final attr in element.attributes) {
      if (attr.name.local == localName) return attr.value;
    }
    return null;
  }

  String? _getAnyAttrEndingWith(XmlElement element, String localName) {
    for (final attr in element.attributes) {
      if (attr.name.local == localName) return attr.value;
    }
    return null;
  }

  String? _mapHighlightColor(String? name) {
    return switch ((name ?? '').toLowerCase()) {
      'yellow' => 'FEF08A',
      'green' => 'BBF7D0',
      'cyan' => 'A5F3FC',
      'magenta' => 'FBCFE8',
      'blue' => 'BFDBFE',
      'red' => 'FECACA',
      'lightgray' || 'lightgrey' => 'E5E7EB',
      _ => null,
    };
  }
}

class _ParsedParagraph {
  const _ParsedParagraph({
    required this.paragraph,
    required this.pageBreakBefore,
    required this.pageBreakAfter,
  });

  final DocxParagraphBlock paragraph;
  final bool pageBreakBefore;
  final bool pageBreakAfter;
}

class _ParsedRun {
  const _ParsedRun({
    required this.runs,
    required this.images,
    required this.hasPageBreak,
  });

  final List<DocxTextRun> runs;
  final List<DocxEmbeddedImage> images;
  final bool hasPageBreak;
}
