import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart' as pdf_lib;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

import '../../../../data/repositories/annotation_repository.dart';
import '../../../../data/repositories/document_repository.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../domain/models/page_annotation.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../../../domain/models/reading_mode.dart';
import '../view_models/pdf_reader_view_model.dart';
import 'widgets/annotation_overlay.dart';
import 'widgets/annotation_toolbar.dart';
import 'widgets/note_dialog.dart';
import 'widgets/reading_settings_sheet.dart';
import 'widgets/thumbnails_sheet.dart';

/// Full-featured local PDF reader with search, reading modes, zoom, rotate,
/// thumbnails, bookmarks, freehand annotations, sticky notes, and PDF export.
class PdfReaderScreen extends StatefulWidget {
  const PdfReaderScreen({
    super.key,
    required this.record,
    required this.documentRepository,
    required this.annotationRepository,
    required this.fileService,
    required this.initialReadingMode,
    required this.initialScrollDirection,
    this.onRecordUpdated,
  });

  final PdfDocumentRecord record;
  final DocumentRepository documentRepository;
  final AnnotationRepository annotationRepository;
  final FileManagementService fileService;
  final ReadingMode initialReadingMode;
  final Axis initialScrollDirection;
  final ValueChanged<PdfDocumentRecord>? onRecordUpdated;

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  late final PdfReaderViewModel _vm = PdfReaderViewModel(
    record: widget.record,
    documentRepository: widget.documentRepository,
    annotationRepository: widget.annotationRepository,
    initialReadingMode: widget.initialReadingMode,
    initialScrollDirection: widget.initialScrollDirection,
  );

  final PdfViewerController _pdfController = PdfViewerController();
  late final PdfTextSearcher _textSearcher = PdfTextSearcher(_pdfController);
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  bool _isExporting = false;
  bool _rotationAppliedOnLoad = false;

  @override
  void initState() {
    super.initState();
    _vm.initialize();
    _textSearcher.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    widget.onRecordUpdated?.call(_vm.record);
    _textSearcher.removeListener(_onSearchChanged);
    _textSearcher.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _vm.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  void _openSearch() {
    _vm.setSearchVisible(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _textSearcher.resetTextSearch();
    _searchController.clear();
    _vm.setSearchVisible(false);
  }

  void _rotateCurrentPage() {
    if (!_pdfController.isReady) return;
    final pageIdx = (_vm.currentPage - 1).clamp(0, _pdfController.pageCount - 1);
    final pages = List<PdfPage>.from(_pdfController.pages);
    pages[pageIdx] = pages[pageIdx].rotatedCW90();
    _pdfController.document.pages = pages;
    _showMessage('تم تدوير الصفحة ${_vm.currentPage}');
  }

  void _rotateAllPages() {
    if (!_pdfController.isReady) return;
    final pages = _pdfController.pages.map((p) => p.rotatedCW90()).toList();
    _pdfController.document.pages = pages;
    unawaited(_vm.updateRotationTurns(1));
    _showMessage('تم تدوير جميع الصفحات 90°');
  }

  Future<void> _openThumbnails() async {
    if (!_pdfController.isReady) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => ThumbnailsSheet(
          document: _pdfController.document,
          currentPage: _vm.currentPage,
          bookmarks: _vm.record.bookmarks,
          onSelectPage: (page) => _pdfController.goToPage(pageNumber: page),
          onToggleBookmark: (page) => _vm.toggleBookmark(page),
        ),
      ),
    );
  }

  Future<void> _openReadingSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ReadingSettingsSheet(
        readingMode: _vm.readingMode,
        scrollDirection: _vm.scrollDirection,
        currentPage: _vm.currentPage,
        pageCount: _vm.pageCount,
        onReadingModeChanged: _vm.setReadingMode,
        onScrollDirectionChanged: _vm.setScrollDirection,
        onRotateCurrentPage: _rotateCurrentPage,
        onRotateAllPages: _rotateAllPages,
        onJumpToPage: (page) => _pdfController.goToPage(pageNumber: page),
      ),
    );
  }

  Future<void> _handleCreateNote(int pageNumber, NormalizedPoint pos) async {
    final result = await showStickyNoteDialog(context);
    if (result == null || result.deleted || result.text == null) return;
    await _vm.addOrUpdateNote(
      pageNumber: pageNumber,
      position: pos,
      text: result.text!,
    );
  }

  Future<void> _handleEditNote(int pageNumber, StickyNoteAnnotation note) async {
    final result = await showStickyNoteDialog(
      context,
      initialText: note.text,
      isEditing: true,
    );
    if (result == null) return;
    if (result.deleted) {
      await _vm.deleteNote(pageNumber: pageNumber, noteId: note.id);
    } else if (result.text != null) {
      await _vm.addOrUpdateNote(
        pageNumber: pageNumber,
        position: note.position,
        text: result.text!,
        existingNoteId: note.id,
      );
    }
  }

  Future<void> _confirmClearPage() async {
    final page = _vm.currentPage;
    if (_vm.annotationsForPage(page).isEmpty) {
      _showMessage('لا توجد تعديلات على هذه الصفحة');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('مسح تعديلات الصفحة'),
        content: Text('هل تريد مسح جميع الرسومات والملاحظات في الصفحة $page؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _vm.clearPageAnnotations(page);
    }
  }

  Future<void> _exportAnnotatedPdf() async {
    if (!_pdfController.isReady || _isExporting) return;
    setState(() => _isExporting = true);
    try {
      final doc = _pdfController.document;
      final outPdf = pw.Document(
        title: '${_vm.record.name} - مع ملاحظات',
        creator: 'ورق PDF',
      );

      for (final page in doc.pages) {
        final scale = 1.6;
        final w = (page.width * scale).round().clamp(300, 1800);
        final h = (page.height * scale).round().clamp(300, 2400);
        final rendered = await page.render(
          width: w,
          height: h,
          fullWidth: w.toDouble(),
          fullHeight: h.toDouble(),
          backgroundColor: 0xFFFFFFFF,
        );
        if (rendered == null) continue;
        final baseImage = await rendered.createImage();
        rendered.dispose();

        final pageAnn = _vm.annotationsForPage(page.pageNumber);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        final targetSize = ui.Size(w.toDouble(), h.toDouble());
        canvas.drawImageRect(
          baseImage,
          ui.Rect.fromLTWH(
            0,
            0,
            baseImage.width.toDouble(),
            baseImage.height.toDouble(),
          ),
          ui.Rect.fromLTWH(0, 0, targetSize.width, targetSize.height),
          ui.Paint(),
        );
        baseImage.dispose();

        // Draw strokes
        for (final stroke in pageAnn.strokes) {
          PageStrokesPainter.paintStrokeOnCanvas(canvas, targetSize, stroke);
        }

        // Draw sticky note markers
        for (final note in pageAnn.notes) {
          final cx = note.position.x * targetSize.width;
          final cy = note.position.y * targetSize.height;
          final pinPaint = ui.Paint()..color = ui.Color(note.colorValue);
          canvas.drawCircle(ui.Offset(cx, cy), 14, pinPaint);
          canvas.drawCircle(
            ui.Offset(cx, cy),
            14,
            ui.Paint()
              ..color = Colors.white
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 2.5,
          );
        }

        final picture = recorder.endRecording();
        final merged = await picture.toImage(w, h);
        final byteData = await merged.toByteData(format: ui.ImageByteFormat.png);
        merged.dispose();
        picture.dispose();
        if (byteData == null) continue;

        final pdfImage = pw.MemoryImage(byteData.buffer.asUint8List());
        outPdf.addPage(
          pw.Page(
            pageFormat: pdf_lib.PdfPageFormat(page.width, page.height),
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Image(pdfImage, fit: pw.BoxFit.fill),
          ),
        );
      }

      final bytes = await outPdf.save();
      final baseName = _vm.record.name.toLowerCase().endsWith('.pdf')
          ? _vm.record.name.substring(0, _vm.record.name.length - 4)
          : _vm.record.name;
      final outFile =
          await widget.fileService.createConvertedOutputFile('${baseName}_ملاحظات');
      await outFile.writeAsBytes(bytes, flush: true);

      await widget.documentRepository.addOrOpenFile(
        sourcePath: outFile.path,
        displayName: outFile.uri.pathSegments.last,
        sourceType: DocumentSourceType.annotatedExport,
        pageCount: doc.pages.length,
        copyToLibrary: false,
      );

      if (!mounted) return;
      _showMessage('تم حفظ نسخة بالملاحظات بنجاح');
      await widget.fileService.shareFile(
        outFile.path,
        title: outFile.uri.pathSegments.last,
      );
    } catch (e) {
      if (mounted) {
        _showMessage('تعذر تصدير النسخة: $e');
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fileExists = File(_vm.record.path).existsSync();

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final mode = _vm.readingMode;
        final isDarkViewer = mode == ReadingMode.dark;
        final isAnnotating = _vm.isAnnotationMode;
        final initialPage = _vm.record.lastPage.clamp(
          1,
          _vm.record.pageCount > 0 ? _vm.record.pageCount : 1,
        );

        return Scaffold(
          backgroundColor: mode.viewerBackgroundColor,
          appBar: _vm.showChrome
              ? AppBar(
                  backgroundColor: isDarkViewer
                      ? const Color(0xFF1A1D24)
                      : theme.colorScheme.surface,
                  foregroundColor: isDarkViewer
                      ? Colors.white
                      : theme.colorScheme.onSurface,
                  titleSpacing: 0,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _vm.record.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_vm.pageCount > 0)
                        Text(
                          'صفحة ${_vm.currentPage} من ${_vm.pageCount}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDarkViewer
                                ? Colors.white70
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'بحث داخل الملف',
                      onPressed: _openSearch,
                      icon: const Icon(Icons.search_rounded),
                    ),
                    IconButton(
                      tooltip: _vm.isCurrentPageBookmarked
                          ? 'إزالة الإشارة المرجعية'
                          : 'إضافة إشارة مرجعية',
                      onPressed: () => _vm.toggleBookmark(),
                      icon: Icon(
                        _vm.isCurrentPageBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: _vm.isCurrentPageBookmarked
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'خيارات',
                      onSelected: (value) async {
                        switch (value) {
                          case 'share':
                            await widget.fileService.shareFile(
                              _vm.record.path,
                              title: _vm.record.name,
                            );
                          case 'export':
                            await _exportAnnotatedPdf();
                          case 'favorite':
                            await _vm.toggleFavorite();
                          case 'rotate_page':
                            _rotateCurrentPage();
                          case 'rotate_all':
                            _rotateAllPages();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'favorite',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              _vm.record.isFavorite
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                            ),
                            title: Text(
                              _vm.record.isFavorite
                                  ? 'إزالة من المفضلة'
                                  : 'إضافة للمفضلة',
                            ),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'rotate_page',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.rotate_right_rounded),
                            title: Text('تدوير الصفحة الحالية'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'rotate_all',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.screen_rotation_alt_rounded),
                            title: Text('تدوير كل الصفحات'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'export',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.ios_share_rounded),
                            title: Text('تصدير نسخة بالتعديلات'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'share',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.share_rounded),
                            title: Text('مشاركة الملف الأصلي'),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : null,
          body: !fileExists
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 52),
                        const SizedBox(height: 12),
                        const Text(
                          'تعذر العثور على ملف الـ PDF على الجهاز.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('رجوع'),
                        ),
                      ],
                    ),
                  ),
                )
              : Stack(
                  children: [
                    Column(
                      children: [
                        if (_vm.isSearchVisible) _buildSearchBar(theme),
                        Expanded(
                          child: GestureDetector(
                            onTap: _vm.toggleChrome,
                            child: PdfViewer.file(
                              _vm.record.path,
                              controller: _pdfController,
                              initialPageNumber: initialPage,
                              params: PdfViewerParams(
                                backgroundColor: mode.viewerBackgroundColor,
                                darkMode: mode.pdfDarkModeSettings,
                                pageImageColorFilter: mode.pageImageColorFilter,
                                layoutStrategy: SequentialPagesLayout(
                                  scrollDirection: _vm.scrollDirection,
                                ),
                                panEnabled:
                                    _vm.effectiveTool == AnnotationTool.pan,
                                scaleEnabled:
                                    _vm.effectiveTool == AnnotationTool.pan,
                                onViewerReady: (document, controller) {
                                  if (!_rotationAppliedOnLoad &&
                                      _vm.record.rotationTurns != 0) {
                                    _rotationAppliedOnLoad = true;
                                    final turns = _vm.record.rotationTurns;
                                    document.pages = document.pages.map((p) {
                                      var rotated = p;
                                      for (var i = 0; i < turns; i++) {
                                        rotated = rotated.rotatedCW90();
                                      }
                                      return rotated;
                                    }).toList();
                                  }
                                  _vm.onDocumentReady(document.pages.length);
                                },
                                onPageChanged: _vm.onPageChanged,
                                pagePaintCallbacks: [
                                  _textSearcher.pageTextMatchPaintCallback,
                                ],
                                pageOverlaysBuilder: (context, pageRect, page) {
                                  return [
                                    Positioned.fill(
                                      child: PageAnnotationOverlay(
                                        pageNumber: page.pageNumber,
                                        pageRect: pageRect,
                                        viewModel: _vm,
                                        onCreateNote: (pos) => _handleCreateNote(
                                          page.pageNumber,
                                          pos,
                                        ),
                                        onEditNote: (note) => _handleEditNote(
                                          page.pageNumber,
                                          note,
                                        ),
                                      ),
                                    ),
                                  ];
                                },
                                errorBannerBuilder:
                                    (context, error, stackTrace, documentRef) {
                                  return Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Text(
                                        'تعذر فتح ملف الـ PDF.\n$error',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  );
                                },
                                loadingBannerBuilder:
                                    (context, bytesDownloaded, totalBytes) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_isExporting)
                      ColoredBox(
                        color: Colors.black54,
                        child: Center(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 22,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 14),
                                  Text(
                                    'جاري تجهيز النسخة مع الملاحظات...',
                                    style: TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
          bottomNavigationBar: !fileExists
              ? null
              : isAnnotating
                  ? AnnotationToolbar(
                      viewModel: _vm,
                      onClearPage: _confirmClearPage,
                      onDone: _vm.toggleAnnotationMode,
                    )
                  : _vm.showChrome
                      ? _ReaderBottomBar(
                          isDarkViewer: isDarkViewer,
                          onThumbnails: _openThumbnails,
                          onReadingSettings: _openReadingSettings,
                          onAnnotate: _vm.toggleAnnotationMode,
                          onZoomOut: () => _pdfController.zoomDown(),
                          onZoomIn: () => _pdfController.zoomUp(),
                          onRotate: _rotateCurrentPage,
                        )
                      : null,
        );
      },
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    final total = _textSearcher.matches.length;
    final current = _textSearcher.currentIndex != null
        ? _textSearcher.currentIndex! + 1
        : 0;
    final query = _searchController.text.trim();

    String statusLabel = '';
    if (query.isNotEmpty) {
      if (_textSearcher.isSearching) {
        statusLabel = 'جاري البحث...';
      } else if (total == 0) {
        statusLabel = 'لا توجد نتائج';
      } else {
        statusLabel = '$current / $total';
      }
    }

    return Material(
      color: theme.colorScheme.surface,
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  final trimmed = value.trim();
                  if (trimmed.isEmpty) {
                    _textSearcher.resetTextSearch();
                  } else {
                    _textSearcher.startTextSearch(
                      trimmed,
                      caseInsensitive: true,
                    );
                  }
                },
                onSubmitted: (value) {
                  if (value.trim().isNotEmpty) {
                    _textSearcher.startTextSearch(
                      value.trim(),
                      caseInsensitive: true,
                    );
                  }
                },
                decoration: InputDecoration(
                  hintText: 'ابحث داخل المستند...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixText: statusLabel.isNotEmpty ? statusLabel : null,
                ),
              ),
            ),
            IconButton(
              tooltip: 'النتيجة السابقة',
              onPressed: total > 0 ? _textSearcher.goToPrevMatch : null,
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            IconButton(
              tooltip: 'النتيجة التالية',
              onPressed: total > 0 ? _textSearcher.goToNextMatch : null,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            IconButton(
              tooltip: 'إغلاق البحث',
              onPressed: _closeSearch,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReaderBottomBar extends StatelessWidget {
  const _ReaderBottomBar({
    required this.isDarkViewer,
    required this.onThumbnails,
    required this.onReadingSettings,
    required this.onAnnotate,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onRotate,
  });

  final bool isDarkViewer;
  final VoidCallback onThumbnails;
  final VoidCallback onReadingSettings;
  final VoidCallback onAnnotate;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;
  final VoidCallback onRotate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = isDarkViewer ? const Color(0xFF1A1D24) : theme.colorScheme.surface;
    final fg = isDarkViewer ? Colors.white : theme.colorScheme.onSurface;

    return Material(
      color: bg,
      elevation: 8,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDarkViewer
                    ? const Color(0xFF2B303A)
                    : theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _BarAction(
                icon: Icons.grid_view_rounded,
                label: 'الصفحات',
                color: fg,
                onTap: onThumbnails,
              ),
              _BarAction(
                icon: Icons.tune_rounded,
                label: 'القراءة',
                color: fg,
                onTap: onReadingSettings,
              ),
              _BarAction(
                icon: Icons.draw_rounded,
                label: 'أدوات',
                color: fg,
                onTap: onAnnotate,
              ),
              _BarAction(
                icon: Icons.zoom_in_rounded,
                label: 'تكبير',
                color: fg,
                onTap: onZoomIn,
              ),
              _BarAction(
                icon: Icons.zoom_out_rounded,
                label: 'تصغير',
                color: fg,
                onTap: onZoomOut,
              ),
              _BarAction(
                icon: Icons.rotate_right_rounded,
                label: 'تدوير',
                color: fg,
                onTap: onRotate,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
