import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/pdf_document_record.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../view_models/home_view_model.dart';

/// Main files tab showing quick actions, search, filters, and recent PDFs.
class FilesTab extends StatelessWidget {
  const FilesTab({
    super.key,
    required this.viewModel,
    required this.onPickPdf,
    required this.onOpenImagesToPdf,
    required this.onOpenWordToPdf,
    required this.onOpenDocument,
  });

  final HomeViewModel viewModel;
  final VoidCallback onPickPdf;
  final VoidCallback onOpenImagesToPdf;
  final VoidCallback onOpenWordToPdf;
  final ValueChanged<PdfDocumentRecord> onOpenDocument;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final docs = viewModel.filteredDocuments;

    return RefreshIndicator(
      onRefresh: viewModel.refreshLibrary,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quick action cards
                  Row(
                    children: [
                      Expanded(
                        child: _QuickActionTile(
                          icon: Icons.folder_open_rounded,
                          label: 'فتح PDF',
                          color: theme.colorScheme.primary,
                          onTap: onPickPdf,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: Icons.collections_rounded,
                          label: 'صور ← PDF',
                          color: AppTheme.imageAccent,
                          onTap: onOpenImagesToPdf,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: Icons.description_rounded,
                          label: 'Word ← PDF',
                          color: AppTheme.wordAccent,
                          onTap: onOpenWordToPdf,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Search field
                  TextField(
                    onChanged: viewModel.setSearchQuery,
                    decoration: const InputDecoration(
                      hintText: 'ابحث في ملفاتك...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Filter chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: FilesFilter.values.map((f) {
                        final selected = viewModel.filter == f;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(f.labelAr),
                            selected: selected,
                            onSelected: (_) => viewModel.setFilter(f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (viewModel.isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (docs.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: viewModel.documents.isEmpty
                    ? Icons.picture_as_pdf_rounded
                    : Icons.search_off_rounded,
                title: viewModel.documents.isEmpty
                    ? 'مكتبتك فارغة حالياً'
                    : 'لا توجد ملفات مطابقة',
                subtitle: viewModel.documents.isEmpty
                    ? 'افتح أي ملف PDF من جهازك أو حوّل الصور وملفات Word إلى PDF محلياً.'
                    : 'جرّب تغيير كلمة البحث أو الفلتر المختار.',
                actionLabel:
                    viewModel.documents.isEmpty ? 'اختيار ملف PDF' : null,
                onAction: viewModel.documents.isEmpty ? onPickPdf : null,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.separated(
                itemCount: docs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final record = docs[index];
                  return _DocumentListCard(
                    record: record,
                    onTap: () => onOpenDocument(record),
                    onToggleFavorite: () => viewModel.toggleFavorite(record.id),
                    onShare: () => viewModel.shareDocument(record),
                    onRemove: () => viewModel.removeDocument(record.id),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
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
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentListCard extends StatelessWidget {
  const _DocumentListCard({
    required this.record,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onShare,
    required this.onRemove,
  });

  final PdfDocumentRecord record;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShare;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = switch (record.sourceType) {
      DocumentSourceType.convertedFromWord => AppTheme.wordAccent,
      DocumentSourceType.convertedFromImages => AppTheme.imageAccent,
      DocumentSourceType.annotatedExport => const Color(0xFF7C3AED),
      DocumentSourceType.opened => theme.colorScheme.primary,
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 56,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  color: accent,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Formatters.fileSize(record.sizeBytes)} • ${Formatters.relativeDate(record.lastOpenedAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (record.pageCount > 0)
                          _MetaBadge(
                            label:
                                'ص ${record.lastPage} / ${record.pageCount}',
                          ),
                        if (record.sourceType != DocumentSourceType.opened)
                          _MetaBadge(
                            label: record.sourceType.labelAr,
                            color: accent,
                          ),
                        if (record.bookmarks.isNotEmpty)
                          _MetaBadge(
                            label: '${record.bookmarks.length} إشارة',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: record.isFavorite ? 'إزالة من المفضلة' : 'مفضلة',
                onPressed: onToggleFavorite,
                icon: Icon(
                  record.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: record.isFavorite
                      ? const Color(0xFFF59E0B)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'المزيد',
                onSelected: (value) {
                  switch (value) {
                    case 'open':
                      onTap();
                    case 'share':
                      onShare();
                    case 'remove':
                      onRemove();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'open',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.open_in_new_rounded),
                      title: Text('فتح'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.share_rounded),
                      title: Text('مشاركة'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('إزالة من القائمة'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveColor = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: effectiveColor,
        ),
      ),
    );
  }
}
