import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../../data/repositories/document_repository.dart';
import '../../../../data/services/docx_parser.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../domain/models/conversion_options.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../view_models/converter_view_model.dart';

/// Offline Word (.docx) -> PDF converter screen with Arabic RTL support,
/// bundled TrueType fonts, structure summary, and text snippet preview.
class WordToPdfScreen extends StatefulWidget {
  const WordToPdfScreen({
    super.key,
    required this.documentRepository,
    required this.fileService,
    required this.onPdfReady,
  });

  final DocumentRepository documentRepository;
  final FileManagementService fileService;
  final ValueChanged<PdfDocumentRecord> onPdfReady;

  @override
  State<WordToPdfScreen> createState() => _WordToPdfScreenState();
}

class _WordToPdfScreenState extends State<WordToPdfScreen> {
  late final ConverterViewModel _vm = ConverterViewModel(
    documentRepository: widget.documentRepository,
    fileService: widget.fileService,
  );

  final TextEditingController _nameController = TextEditingController();
  ConversionPageSize _pageSize = ConversionPageSize.a4;
  ConversionOrientation _orientation = ConversionOrientation.portrait;
  ConversionMargin _margin = ConversionMargin.normal;
  WordPdfFontStyle _fontStyle = WordPdfFontStyle.modernSans;
  WordTextDirectionMode _directionMode = WordTextDirectionMode.auto;
  bool _includePageNumbers = true;

  @override
  void dispose() {
    _nameController.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    await _vm.pickAndParseWordFile();
    if (!mounted) return;
    if (_vm.wordFileName != null) {
      _nameController.text = p.basenameWithoutExtension(_vm.wordFileName!);
    }
  }

  Future<void> _runConversion() async {
    final fallbackName = _vm.wordFileName != null
        ? p.basenameWithoutExtension(_vm.wordFileName!)
        : 'مستند_Word';
    final outputName = _nameController.text.trim().isEmpty
        ? fallbackName
        : _nameController.text.trim();

    final record = await _vm.convertWordToPdf(
      WordToPdfOptions(
        outputName: outputName,
        pageSize: _pageSize,
        orientation: _orientation,
        margin: _margin,
        fontStyle: _fontStyle,
        directionMode: _directionMode,
        includePageNumbers: _includePageNumbers,
      ),
    );
    if (!mounted || record == null) return;
    await _showSuccessDialog(record);
  }

  Future<void> _showSuccessDialog(PdfDocumentRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.check_circle_rounded,
          color: AppTheme.wordAccent,
          size: 44,
        ),
        title: const Text('تم تحويل ملف Word بنجاح'),
        content: Text(
          'تم إنشاء ملف "${record.name}" بعدد ${record.pageCount} صفحة وحفظه في مكتبتك.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await widget.fileService.shareFile(
                record.path,
                title: record.name,
              );
            },
            icon: const Icon(Icons.share_rounded),
            label: const Text('مشاركة'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pop();
              widget.onPdfReady(record);
            },
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('فتح الـ PDF'),
          ),
        ],
      ),
    );
  }

  String _extractPreviewSnippet(DocxDocument doc) {
    final buffer = StringBuffer();
    var lines = 0;
    for (final block in doc.blocks) {
      if (block is DocxParagraphBlock) {
        final t = block.plainText.trim();
        if (t.isEmpty) continue;
        buffer.writeln(t);
        lines++;
        if (lines >= 5 || buffer.length > 260) break;
      }
    }
    return buffer.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final doc = _vm.parsedWordDoc;
        final summary = doc?.summary;
        final snippet = doc != null ? _extractPreviewSnippet(doc) : '';

        return Scaffold(
          appBar: AppBar(
            title: const Text('تحويل Word إلى PDF'),
            actions: [
              if (doc != null)
                TextButton(
                  onPressed: _vm.isBusy ? null : _vm.clearWordFile,
                  child: const Text('تغيير الملف'),
                ),
            ],
          ),
          body: Stack(
            children: [
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  if (_vm.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                color: theme.colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _vm.errorMessage!,
                                  style: TextStyle(
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _vm.clearError,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (doc == null)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _vm.isBusy ? null : _pickFile,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 40,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  color: AppTheme.wordAccent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: const Icon(
                                  Icons.description_rounded,
                                  size: 36,
                                  color: AppTheme.wordAccent,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'اختر ملف Word (.docx)',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'يتم التحويل محلياً بالكامل بدون إنترنت مع دعم اللغة العربية، العناوين، الجداول، القوائم، والصور المدمجة.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: _vm.isBusy ? null : _pickFile,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.wordAccent,
                                ),
                                icon: const Icon(Icons.upload_file_rounded),
                                label: const Text('اختيار ملف Word'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    // Selected file summary card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.wordAccent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.description_rounded,
                                    color: AppTheme.wordAccent,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _vm.wordFileName ?? 'document.docx',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        Formatters.fileSize(
                                          _vm.wordFileSizeBytes,
                                        ),
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (summary != null) ...[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (summary.headings > 0)
                                    _StatPill(
                                      icon: Icons.title_rounded,
                                      label: '${summary.headings} عنوان',
                                    ),
                                  if (summary.paragraphs > 0)
                                    _StatPill(
                                      icon: Icons.notes_rounded,
                                      label: '${summary.paragraphs} فقرة',
                                    ),
                                  if (summary.listItems > 0)
                                    _StatPill(
                                      icon: Icons.format_list_bulleted_rounded,
                                      label: '${summary.listItems} عنصر قائمة',
                                    ),
                                  if (summary.tables > 0)
                                    _StatPill(
                                      icon: Icons.table_chart_outlined,
                                      label: '${summary.tables} جدول',
                                    ),
                                  if (summary.images > 0)
                                    _StatPill(
                                      icon: Icons.image_outlined,
                                      label: '${summary.images} صورة',
                                    ),
                                  if (summary.containsArabic)
                                    const _StatPill(
                                      icon: Icons.format_textdirection_r_to_l_rounded,
                                      label: 'دعم عربي RTL',
                                    ),
                                ],
                              ),
                            ],
                            if (snippet.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  snippet,
                                  maxLines: 5,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Conversion options
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'خيارات التحويل',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'اسم ملف الـ PDF الناتج',
                                suffixText: '.pdf',
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'نوع الخط العربي',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SegmentedButton<WordPdfFontStyle>(
                              segments: WordPdfFontStyle.values
                                  .map(
                                    (f) => ButtonSegment(
                                      value: f,
                                      label: Text(
                                        f == WordPdfFontStyle.modernSans
                                            ? 'IBM Plex عصري'
                                            : 'Amiri رسمي',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              selected: <WordPdfFontStyle>{_fontStyle},
                              onSelectionChanged: (sel) {
                                setState(() => _fontStyle = sel.first);
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'اتجاه النص',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SegmentedButton<WordTextDirectionMode>(
                              segments: WordTextDirectionMode.values
                                  .map(
                                    (d) => ButtonSegment(
                                      value: d,
                                      label: Text(
                                        switch (d) {
                                          WordTextDirectionMode.auto => 'تلقائي',
                                          WordTextDirectionMode.rtl => 'يمين لليسار',
                                          WordTextDirectionMode.ltr => 'يسار لليمين',
                                        },
                                      ),
                                    ),
                                  )
                                  .toList(),
                              selected: <WordTextDirectionMode>{_directionMode},
                              onSelectionChanged: (sel) {
                                setState(() => _directionMode = sel.first);
                              },
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'مقاس الصفحة',
                                        style:
                                            theme.textTheme.labelMedium?.copyWith(
                                          color:
                                              theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      SegmentedButton<ConversionPageSize>(
                                        segments: const [
                                          ButtonSegment(
                                            value: ConversionPageSize.a4,
                                            label: Text('A4'),
                                          ),
                                          ButtonSegment(
                                            value: ConversionPageSize.letter,
                                            label: Text('Letter'),
                                          ),
                                        ],
                                        selected: <ConversionPageSize>{_pageSize},
                                        onSelectionChanged: (sel) {
                                          setState(() => _pageSize = sel.first);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'الاتجاه',
                                        style:
                                            theme.textTheme.labelMedium?.copyWith(
                                          color:
                                              theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      SegmentedButton<ConversionOrientation>(
                                        segments: ConversionOrientation.values
                                            .map(
                                              (o) => ButtonSegment(
                                                value: o,
                                                label: Text(o.labelAr),
                                              ),
                                            )
                                            .toList(),
                                        selected: <ConversionOrientation>{
                                          _orientation,
                                        },
                                        onSelectionChanged: (sel) {
                                          setState(
                                            () => _orientation = sel.first,
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'الهوامش',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SegmentedButton<ConversionMargin>(
                              segments: ConversionMargin.values
                                  .map(
                                    (m) => ButtonSegment(
                                      value: m,
                                      label: Text(m.labelAr),
                                    ),
                                  )
                                  .toList(),
                              selected: <ConversionMargin>{_margin},
                              onSelectionChanged: (sel) {
                                setState(() => _margin = sel.first);
                              },
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('إضافة أرقام الصفحات'),
                              value: _includePageNumbers,
                              onChanged: (val) {
                                setState(() => _includePageNumbers = val);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Card(
                    color: theme.colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'خصوصية كاملة: التحويل يتم داخل جهازك فقط بدون رفع الملف لأي خادم خارجي. الصيغة المدعومة مباشرة هي .docx.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (_vm.isBusy)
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
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 14),
                            Text(
                              _vm.statusMessage ?? 'جاري المعالجة...',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: doc == null
              ? null
              : SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton.icon(
                      onPressed: _vm.isBusy ? null : _runConversion,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.wordAccent,
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded),
                      label: const Text('تحويل إلى PDF'),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
