import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/document_repository.dart';
import '../../../../data/services/file_management_service.dart';
import '../../../../domain/models/conversion_options.dart';
import '../../../../domain/models/pdf_document_record.dart';
import '../../../core/theme/app_theme.dart';
import '../view_models/converter_view_model.dart';

/// Interactive screen for picking, reordering, rotating, and converting images into PDF.
class ImageToPdfScreen extends StatefulWidget {
  const ImageToPdfScreen({
    super.key,
    required this.documentRepository,
    required this.fileService,
    required this.onPdfReady,
  });

  final DocumentRepository documentRepository;
  final FileManagementService fileService;
  final ValueChanged<PdfDocumentRecord> onPdfReady;

  @override
  State<ImageToPdfScreen> createState() => _ImageToPdfScreenState();
}

class _ImageToPdfScreenState extends State<ImageToPdfScreen> {
  late final ConverterViewModel _vm = ConverterViewModel(
    documentRepository: widget.documentRepository,
    fileService: widget.fileService,
  );

  final TextEditingController _nameController = TextEditingController(
    text: 'صور_إلى_PDF',
  );
  ConversionPageSize _pageSize = ConversionPageSize.a4;
  ConversionOrientation _orientation = ConversionOrientation.portrait;
  ConversionMargin _margin = ConversionMargin.small;

  @override
  void dispose() {
    _nameController.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _runConversion() async {
    final outputName = _nameController.text.trim().isEmpty
        ? 'صور_إلى_PDF'
        : _nameController.text.trim();
    final record = await _vm.convertImagesToPdf(
      ImageToPdfOptions(
        outputName: outputName,
        pageSize: _pageSize,
        orientation: _orientation,
        margin: _margin,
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
          color: AppTheme.imageAccent,
          size: 44,
        ),
        title: const Text('تم التحويل بنجاح'),
        content: Text(
          'تم إنشاء ملف "${record.name}" بعدد ${record.pageCount} صفحة وحفظه في ملفاتك.',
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final images = _vm.selectedImages;
        return Scaffold(
          appBar: AppBar(
            title: const Text('تحويل الصور إلى PDF'),
            actions: [
              if (images.isNotEmpty)
                TextButton(
                  onPressed: _vm.isBusy ? null : _vm.clearSelectedImages,
                  child: const Text('مسح الكل'),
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
                      child: MaterialBanner(
                        backgroundColor: theme.colorScheme.errorContainer,
                        content: Text(_vm.errorMessage!),
                        actions: [
                          TextButton(
                            onPressed: _vm.clearError,
                            child: const Text('إغلاق'),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed:
                              _vm.isBusy ? null : _vm.pickImagesFromGallery,
                          icon: const Icon(Icons.photo_library_rounded),
                          label: const Text('اختيار من المعرض'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _vm.isBusy ? null : _vm.captureImageFromCamera,
                          icon: const Icon(Icons.camera_alt_rounded),
                          label: const Text('تصوير مستند'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (images.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 40,
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: AppTheme.imageAccent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.collections_rounded,
                                size: 32,
                                color: AppTheme.imageAccent,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'لم تقم بإضافة صور بعد',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'اختر صورة أو أكثر من المعرض أو صوّر بالكاميرا، ويمكنك إعادة ترتيبها وتدوير كل صورة قبل التحويل.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Text(
                          'الصور المختارة (${images.length})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'اسحب لإعادة الترتيب',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: images.length,
                      onReorderItem: _vm.reorderImages,
                      itemBuilder: (context, index) {
                        final item = images[index];
                        return Card(
                          key: ValueKey(item.id),
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ReorderableDragStartListener(
                                  index: index,
                                  child: Icon(
                                    Icons.drag_indicator_rounded,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: RotatedBox(
                                        quarterTurns: item.rotationQuarterTurns,
                                        child: Image.file(
                                          File(item.path),
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            width: 52,
                                            height: 52,
                                            color: theme
                                                .colorScheme.surfaceContainer,
                                            child: const Icon(
                                              Icons.broken_image_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      left: 0,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: Colors.black87,
                                          borderRadius: BorderRadius.only(
                                            topRight: Radius.circular(6),
                                          ),
                                        ),
                                        child: Text(
                                          '${index + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            title: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text('صفحة رقم ${index + 1}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تدوير الصورة',
                                  onPressed: () => _vm.rotateImage(index),
                                  icon: const Icon(Icons.rotate_right_rounded),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  onPressed: () => _vm.removeImage(index),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إعدادات ملف الـ PDF',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'اسم الملف الناتج',
                              suffixText: '.pdf',
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'مقاس الصفحة',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SegmentedButton<ConversionPageSize>(
                            segments: ConversionPageSize.values
                                .map(
                                  (size) => ButtonSegment(
                                    value: size,
                                    label: Text(size.labelAr),
                                  ),
                                )
                                .toList(),
                            selected: <ConversionPageSize>{_pageSize},
                            onSelectionChanged: (sel) {
                              setState(() => _pageSize = sel.first);
                            },
                          ),
                          if (_pageSize != ConversionPageSize.fitImage) ...[
                            const SizedBox(height: 14),
                            Text(
                              'الاتجاه',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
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
                              selected: <ConversionOrientation>{_orientation},
                              onSelectionChanged: (sel) {
                                setState(() => _orientation = sel.first);
                              },
                            ),
                          ],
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
                              _vm.statusMessage ?? 'جاري التحويل...',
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
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton.icon(
                onPressed:
                    images.isEmpty || _vm.isBusy ? null : _runConversion,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.imageAccent,
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded),
                label: Text(
                  images.isEmpty
                      ? 'تحويل إلى PDF'
                      : 'تحويل ${images.length} صورة إلى PDF',
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
