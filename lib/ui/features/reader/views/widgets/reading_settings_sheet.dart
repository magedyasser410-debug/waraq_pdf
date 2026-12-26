import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/reading_mode.dart';

/// Bottom sheet for choosing reading mode, scroll direction, rotation, and jumping to a page.
class ReadingSettingsSheet extends StatefulWidget {
  const ReadingSettingsSheet({
    super.key,
    required this.readingMode,
    required this.scrollDirection,
    required this.currentPage,
    required this.pageCount,
    required this.onReadingModeChanged,
    required this.onScrollDirectionChanged,
    required this.onRotateCurrentPage,
    required this.onRotateAllPages,
    required this.onJumpToPage,
  });

  final ReadingMode readingMode;
  final Axis scrollDirection;
  final int currentPage;
  final int pageCount;
  final ValueChanged<ReadingMode> onReadingModeChanged;
  final ValueChanged<Axis> onScrollDirectionChanged;
  final VoidCallback onRotateCurrentPage;
  final VoidCallback onRotateAllPages;
  final ValueChanged<int> onJumpToPage;

  @override
  State<ReadingSettingsSheet> createState() => _ReadingSettingsSheetState();
}

class _ReadingSettingsSheetState extends State<ReadingSettingsSheet> {
  late ReadingMode _mode = widget.readingMode;
  late Axis _scroll = widget.scrollDirection;
  late final TextEditingController _pageController = TextEditingController(
    text: '${widget.currentPage}',
  );

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'إعدادات القراءة',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'وضع الإضاءة',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: ReadingMode.values.map((mode) {
                  final selected = _mode == mode;
                  final previewColor = switch (mode) {
                    ReadingMode.light => const Color(0xFFFFFFFF),
                    ReadingMode.sepia => const Color(0xFFF3E5C8),
                    ReadingMode.dark => const Color(0xFF1A1D24),
                    ReadingMode.grayscale => const Color(0xFFD9D9D9),
                  };
                  final textColor = mode == ReadingMode.dark
                      ? Colors.white
                      : const Color(0xFF1F2937);

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() => _mode = mode);
                          widget.onReadingModeChanged(mode);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: previewColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant,
                              width: selected ? 2.2 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'أب',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                mode.labelAr,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Text(
                'اتجاه التمرير',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<Axis>(
                segments: const [
                  ButtonSegment(
                    value: Axis.vertical,
                    icon: Icon(Icons.swap_vert_rounded),
                    label: Text('عمودي'),
                  ),
                  ButtonSegment(
                    value: Axis.horizontal,
                    icon: Icon(Icons.swap_horiz_rounded),
                    label: Text('أفقي'),
                  ),
                ],
                selected: <Axis>{_scroll},
                onSelectionChanged: (selection) {
                  final next = selection.first;
                  setState(() => _scroll = next);
                  widget.onScrollDirectionChanged(next);
                },
              ),
              const SizedBox(height: 18),
              Text(
                'التدوير',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onRotateCurrentPage,
                      icon: const Icon(Icons.rotate_right_rounded),
                      label: const Text('تدوير الصفحة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onRotateAllPages,
                      icon: const Icon(Icons.screen_rotation_alt_rounded),
                      label: const Text('تدوير الكل'),
                    ),
                  ),
                ],
              ),
              if (widget.pageCount > 1) ...[
                const SizedBox(height: 18),
                Text(
                  'الانتقال إلى صفحة',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pageController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: '1 - ${widget.pageCount}',
                          suffixText: 'من ${widget.pageCount}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        final target = int.tryParse(_pageController.text.trim());
                        if (target != null &&
                            target >= 1 &&
                            target <= widget.pageCount) {
                          Navigator.of(context).pop();
                          widget.onJumpToPage(target);
                        }
                      },
                      child: const Text('انتقال'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
