import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// Bottom sheet displaying page thumbnails and bookmarked pages filter.
class ThumbnailsSheet extends StatefulWidget {
  const ThumbnailsSheet({
    super.key,
    required this.document,
    required this.currentPage,
    required this.bookmarks,
    required this.onSelectPage,
    required this.onToggleBookmark,
  });

  final PdfDocument document;
  final int currentPage;
  final List<int> bookmarks;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<int> onToggleBookmark;

  @override
  State<ThumbnailsSheet> createState() => _ThumbnailsSheetState();
}

class _ThumbnailsSheetState extends State<ThumbnailsSheet> {
  bool _onlyBookmarks = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.document.pages.length;
    final pages = _onlyBookmarks
        ? widget.bookmarks.where((p) => p >= 1 && p <= total).toList()
        : List<int>.generate(total, (i) => i + 1);

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        minChildSize: 0.38,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Text(
                      'الصفحات ($total)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    FilterChip(
                      selected: _onlyBookmarks,
                      label: Text('الإشارات (${widget.bookmarks.length})'),
                      avatar: Icon(
                        _onlyBookmarks
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 16,
                      ),
                      onSelected: (value) {
                        setState(() => _onlyBookmarks = value);
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: pages.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد إشارات مرجعية محفوظة بعد',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : GridView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.all(14),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: pages.length,
                        itemBuilder: (context, index) {
                          final pageNumber = pages[index];
                          final isCurrent = pageNumber == widget.currentPage;
                          final isBookmarked =
                              widget.bookmarks.contains(pageNumber);
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onSelectPage(pageNumber);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isCurrent
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.outlineVariant,
                                  width: isCurrent ? 2.2 : 1,
                                ),
                                color: theme.colorScheme.surfaceContainerLow,
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        4,
                                        4,
                                        4,
                                        24,
                                      ),
                                      child: PdfPageView(
                                        document: widget.document,
                                        pageNumber: pageNumber,
                                        maximumDpi: 90,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () =>
                                          widget.onToggleBookmark(pageNumber),
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: BoxDecoration(
                                          color: isBookmarked
                                              ? theme.colorScheme.primary
                                              : Colors.black38,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Icon(
                                          isBookmarked
                                              ? Icons.bookmark_rounded
                                              : Icons.bookmark_border_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      height: 22,
                                      color: isCurrent
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.surfaceContainer,
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$pageNumber',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isCurrent
                                              ? theme.colorScheme.onPrimary
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
