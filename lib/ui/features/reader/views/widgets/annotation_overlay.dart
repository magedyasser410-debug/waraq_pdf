import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/page_annotation.dart';
import '../../view_models/pdf_reader_view_model.dart';

/// Interactive per-page overlay rendering freehand strokes, highlights, and sticky notes.
class PageAnnotationOverlay extends StatefulWidget {
  const PageAnnotationOverlay({
    super.key,
    required this.pageNumber,
    required this.pageRect,
    required this.viewModel,
    required this.onCreateNote,
    required this.onEditNote,
  });

  final int pageNumber;
  final Rect pageRect;
  final PdfReaderViewModel viewModel;
  final void Function(NormalizedPoint position) onCreateNote;
  final void Function(StickyNoteAnnotation note) onEditNote;

  @override
  State<PageAnnotationOverlay> createState() => _PageAnnotationOverlayState();
}

class _PageAnnotationOverlayState extends State<PageAnnotationOverlay> {
  List<NormalizedPoint> _activePoints = <NormalizedPoint>[];

  NormalizedPoint _toNormalized(Offset localPosition) {
    final w = widget.pageRect.width <= 0 ? 1.0 : widget.pageRect.width;
    final h = widget.pageRect.height <= 0 ? 1.0 : widget.pageRect.height;
    return NormalizedPoint(
      (localPosition.dx / w).clamp(0.0, 1.0),
      (localPosition.dy / h).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final tool = vm.effectiveTool;
    final pageData = vm.annotationsForPage(widget.pageNumber);

    final activeStroke = (_activePoints.length >= 2 &&
            (tool == AnnotationTool.pen || tool == AnnotationTool.highlighter))
        ? AnnotationStroke(
            id: '_active',
            type: tool == AnnotationTool.highlighter
                ? StrokeType.highlighter
                : StrokeType.pen,
            colorValue: vm.activeColorValue,
            strokeWidthFraction: vm.activeWidthFraction,
            opacity: tool == AnnotationTool.highlighter ? 0.36 : 1.0,
            points: _activePoints,
          )
        : null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Existing + live strokes layer
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: PageStrokesPainter(
                strokes: pageData.strokes,
                activeStroke: activeStroke,
              ),
            ),
          ),
        ),

        // Interactive gesture layer when drawing / highlighting / erasing / adding note
        if (tool != AnnotationTool.pan)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: tool == AnnotationTool.note
                  ? (details) =>
                      widget.onCreateNote(_toNormalized(details.localPosition))
                  : tool == AnnotationTool.eraser
                      ? (details) => vm.eraseStrokeNear(
                            pageNumber: widget.pageNumber,
                            point: _toNormalized(details.localPosition),
                          )
                      : null,
              onPanStart: (tool == AnnotationTool.pen ||
                      tool == AnnotationTool.highlighter ||
                      tool == AnnotationTool.eraser)
                  ? (details) {
                      final norm = _toNormalized(details.localPosition);
                      if (tool == AnnotationTool.eraser) {
                        vm.eraseStrokeNear(
                          pageNumber: widget.pageNumber,
                          point: norm,
                        );
                      } else {
                        setState(() => _activePoints = <NormalizedPoint>[norm]);
                      }
                    }
                  : null,
              onPanUpdate: (tool == AnnotationTool.pen ||
                      tool == AnnotationTool.highlighter ||
                      tool == AnnotationTool.eraser)
                  ? (details) {
                      final norm = _toNormalized(details.localPosition);
                      if (tool == AnnotationTool.eraser) {
                        vm.eraseStrokeNear(
                          pageNumber: widget.pageNumber,
                          point: norm,
                        );
                      } else {
                        setState(() {
                          _activePoints = <NormalizedPoint>[
                            ..._activePoints,
                            norm,
                          ];
                        });
                      }
                    }
                  : null,
              onPanEnd: (tool == AnnotationTool.pen ||
                      tool == AnnotationTool.highlighter)
                  ? (_) {
                      final points = List<NormalizedPoint>.from(_activePoints);
                      setState(() => _activePoints = <NormalizedPoint>[]);
                      vm.addStroke(
                        pageNumber: widget.pageNumber,
                        type: tool == AnnotationTool.highlighter
                            ? StrokeType.highlighter
                            : StrokeType.pen,
                        points: points,
                      );
                    }
                  : null,
              child: const SizedBox.expand(),
            ),
          ),

        // Sticky notes pins (always tappable)
        for (final note in pageData.notes)
          Positioned(
            left: (note.position.x * widget.pageRect.width - 14)
                .clamp(0.0, (widget.pageRect.width - 28).clamp(0.0, double.infinity)),
            top: (note.position.y * widget.pageRect.height - 14)
                .clamp(0.0, (widget.pageRect.height - 28).clamp(0.0, double.infinity)),
            child: Tooltip(
              message: note.text,
              child: GestureDetector(
                onTap: () => widget.onEditNote(note),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Color(note.colorValue),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.sticky_note_2_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// CustomPainter used both in the interactive viewer and when exporting annotated PDFs.
class PageStrokesPainter extends CustomPainter {
  const PageStrokesPainter({
    required this.strokes,
    this.activeStroke,
  });

  final List<AnnotationStroke> strokes;
  final AnnotationStroke? activeStroke;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      _paintStroke(canvas, size, stroke);
    }
    if (activeStroke != null) {
      _paintStroke(canvas, size, activeStroke!);
    }
  }

  static void paintStrokeOnCanvas(
    Canvas canvas,
    Size size,
    AnnotationStroke stroke,
  ) {
    _paintStroke(canvas, size, stroke);
  }

  static void _paintStroke(
    Canvas canvas,
    Size size,
    AnnotationStroke stroke,
  ) {
    if (stroke.points.isEmpty) return;
    final paint = Paint()
      ..color = Color(stroke.colorValue).withValues(alpha: stroke.opacity)
      ..strokeWidth = (stroke.strokeWidthFraction * size.width).clamp(1.2, 60.0)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..blendMode = stroke.type == StrokeType.highlighter
          ? BlendMode.multiply
          : BlendMode.srcOver;

    if (stroke.points.length == 1) {
      final p0 = Offset(
        stroke.points.first.x * size.width,
        stroke.points.first.y * size.height,
      );
      canvas.drawCircle(p0, paint.strokeWidth / 2, paint..style = PaintingStyle.fill);
      return;
    }

    final path = Path()
      ..moveTo(
        stroke.points.first.x * size.width,
        stroke.points.first.y * size.height,
      );

    for (var i = 1; i < stroke.points.length - 1; i++) {
      final p0 = stroke.points[i];
      final p1 = stroke.points[i + 1];
      final midX = ((p0.x + p1.x) / 2) * size.width;
      final midY = ((p0.y + p1.y) / 2) * size.height;
      path.quadraticBezierTo(
        p0.x * size.width,
        p0.y * size.height,
        midX,
        midY,
      );
    }

    final last = stroke.points.last;
    path.lineTo(last.x * size.width, last.y * size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant PageStrokesPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activeStroke != activeStroke;
  }
}
