import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/page_annotation.dart';
import '../../view_models/pdf_reader_view_model.dart';

/// Bottom toolbar for freehand pen, highlighter, sticky notes, and eraser.
class AnnotationToolbar extends StatelessWidget {
  const AnnotationToolbar({
    super.key,
    required this.viewModel,
    required this.onClearPage,
    required this.onDone,
  });

  final PdfReaderViewModel viewModel;
  final VoidCallback onClearPage;
  final VoidCallback onDone;

  static const List<int> _penColors = <int>[
    0xFFB91C1C, // Crimson
    0xFF1D4ED8, // Royal Blue
    0xFF0F766E, // Teal
    0xFF111827, // Ink Black
    0xFF7C3AED, // Violet
  ];

  static const List<int> _highlighterColors = <int>[
    0xFFFACC15, // Yellow
    0xFF4ADE80, // Green
    0xFF60A5FA, // Blue
    0xFFF472B6, // Pink
    0xFFFB923C, // Orange
  ];

  static const List<int> _noteColors = <int>[
    0xFFF59E0B, // Amber
    0xFFEF4444, // Red
    0xFF3B82F6, // Blue
    0xFF10B981, // Emerald
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tool = viewModel.activeTool;
    final colors = switch (tool) {
      AnnotationTool.highlighter => _highlighterColors,
      AnnotationTool.note => _noteColors,
      _ => _penColors,
    };
    final showStyleRow = tool == AnnotationTool.pen ||
        tool == AnnotationTool.highlighter ||
        tool == AnnotationTool.note;

    return Material(
      color: theme.colorScheme.surface,
      elevation: 10,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Tool picker + undo/clear/done
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ToolChip(
                      icon: Icons.pan_tool_alt_rounded,
                      label: 'تصفح',
                      selected: tool == AnnotationTool.pan,
                      onTap: () => viewModel.setActiveTool(AnnotationTool.pan),
                    ),
                    const SizedBox(width: 6),
                    _ToolChip(
                      icon: Icons.edit_rounded,
                      label: 'قلم',
                      selected: tool == AnnotationTool.pen,
                      onTap: () => viewModel.setActiveTool(AnnotationTool.pen),
                    ),
                    const SizedBox(width: 6),
                    _ToolChip(
                      icon: Icons.border_color_rounded,
                      label: 'تظليل',
                      selected: tool == AnnotationTool.highlighter,
                      onTap: () =>
                          viewModel.setActiveTool(AnnotationTool.highlighter),
                    ),
                    const SizedBox(width: 6),
                    _ToolChip(
                      icon: Icons.sticky_note_2_rounded,
                      label: 'ملاحظة',
                      selected: tool == AnnotationTool.note,
                      onTap: () => viewModel.setActiveTool(AnnotationTool.note),
                    ),
                    const SizedBox(width: 6),
                    _ToolChip(
                      icon: Icons.auto_fix_normal_rounded,
                      label: 'ممحاة',
                      selected: tool == AnnotationTool.eraser,
                      onTap: () =>
                          viewModel.setActiveTool(AnnotationTool.eraser),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: 'تراجع',
                      onPressed: viewModel.canUndo
                          ? viewModel.undoLastAnnotation
                          : null,
                      icon: const Icon(Icons.undo_rounded),
                    ),
                    IconButton(
                      tooltip: 'مسح الصفحة',
                      onPressed: onClearPage,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                    FilledButton.tonal(
                      onPressed: onDone,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                      ),
                      child: const Text('تم'),
                    ),
                  ],
                ),
              ),
              if (showStyleRow) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Color swatches
                    for (final c in colors)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: GestureDetector(
                          onTap: () => viewModel.setActiveColor(c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: viewModel.activeColorValue == c ? 28 : 24,
                            height: viewModel.activeColorValue == c ? 28 : 24,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: viewModel.activeColorValue == c
                                    ? theme.colorScheme.onSurface
                                    : Colors.black12,
                                width: viewModel.activeColorValue == c ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (tool == AnnotationTool.pen ||
                        tool == AnnotationTool.highlighter) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Slider(
                          value: viewModel.activeWidthFraction,
                          min: tool == AnnotationTool.highlighter
                              ? 0.014
                              : 0.002,
                          max: tool == AnnotationTool.highlighter
                              ? 0.055
                              : 0.015,
                          onChanged: viewModel.setActiveWidthFraction,
                        ),
                      ),
                    ],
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

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.surfaceContainer;
    final fg = selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
