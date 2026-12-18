import 'package:flutter/material.dart';
import 'package:easy_calculator/features/math_notes/domain/models/drawing_stroke.dart';

/// Helper to parse hex strings (e.g. '#64AFFA' or '#FF64AFFA') into [Color].
Color parseHexColor(String hex, {Color fallback = const Color(0xFF64AFFA)}) {
  try {
    String cleanHex = hex.replaceAll('#', '').trim();
    if (cleanHex.length == 6) {
      cleanHex = 'FF$cleanHex';
    }
    if (cleanHex.length == 8) {
      return Color(int.parse(cleanHex, radix: 16));
    }
    return fallback;
  } catch (_) {
    return fallback;
  }
}

/// Transparent, full-page freeform drawing overlay layered directly over the
/// Math Notes scrollable document surface.
///
/// - Renders all committed strokes in document coordinates so they stay aligned
///   with text during scrolling, editing, reopening, and orientation changes.
/// - Uses two isolated [RepaintBoundary] paint layers so active ink strokes and
///   eraser cursor feedback paint at full frame rate without rebuilding the
///   underlying text fields.
/// - Supports single-finger drawing/erasing and automatic two-finger scrolling
///   while drawing mode is active.
/// - Completely ignores pointer events when in typing mode or scroll-tool mode
///   so typing gestures never accidentally create strokes.
class FreeformDrawingOverlay extends StatefulWidget {
  const FreeformDrawingOverlay({
    super.key,
    required this.strokes,
    this.externalActivePoints = const [],
    this.activeColorHex = '#64AFFA',
    this.activeStrokeWidth = 3.0,
    this.isDrawingMode = false,
    this.activeTool = DrawingTool.pen,
    this.documentWidth = 0.0,
    this.scrollController,
    this.onStrokeCompleted,
    this.onEraseStart,
    this.onEraseMove,
    this.onEraseEnd,
    this.onEraseCancel,
  });

  final List<DrawingStroke> strokes;
  final List<StrokePoint> externalActivePoints;
  final String activeColorHex;
  final double activeStrokeWidth;
  final bool isDrawingMode;
  final DrawingTool activeTool;
  final double documentWidth;
  final ScrollController? scrollController;
  final void Function(List<StrokePoint> points, double referenceWidth)?
  onStrokeCompleted;
  final VoidCallback? onEraseStart;
  final void Function(Offset localPosition, double currentWidth)? onEraseMove;
  final VoidCallback? onEraseEnd;
  final VoidCallback? onEraseCancel;

  @override
  State<FreeformDrawingOverlay> createState() => _FreeformDrawingOverlayState();
}

class _FreeformDrawingOverlayState extends State<FreeformDrawingOverlay> {
  final ValueNotifier<List<StrokePoint>> _liveStrokePoints =
      ValueNotifier<List<StrokePoint>>(const []);
  final ValueNotifier<Offset?> _eraserCursor = ValueNotifier<Offset?>(null);

  final Map<int, Offset> _activePointers = {};
  int? _activePointerId;
  bool _isTwoFingerScrolling = false;

  static const double _minPointDistance = 1.5;

  bool get _capturesInput =>
      widget.isDrawingMode &&
      (widget.activeTool == DrawingTool.pen ||
          widget.activeTool == DrawingTool.eraser);

  @override
  void didUpdateWidget(covariant FreeformDrawingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isDrawingMode ||
        oldWidget.activeTool != widget.activeTool ||
        oldWidget.isDrawingMode != widget.isDrawingMode) {
      _resetTransientGestureState();
    }
  }

  void _resetTransientGestureState() {
    _activePointers.clear();
    _activePointerId = null;
    _isTwoFingerScrolling = false;
    if (_liveStrokePoints.value.isNotEmpty) {
      _liveStrokePoints.value = const [];
    }
    if (_eraserCursor.value != null) {
      _eraserCursor.value = null;
    }
  }

  @override
  void dispose() {
    _liveStrokePoints.dispose();
    _eraserCursor.dispose();
    super.dispose();
  }

  Offset _clampLocal(Offset local, Size size) {
    final maxW = size.width > 0 ? size.width : widget.documentWidth;
    final clampedX = maxW > 0 ? local.dx.clamp(0.0, maxW) : local.dx;
    final clampedY = local.dy < 0 ? 0.0 : local.dy;
    return Offset(clampedX, clampedY);
  }

  double _resolveWidth(Size size) {
    if (size.width > 0) return size.width;
    return widget.documentWidth;
  }

  void _handlePointerDown(PointerDownEvent event, Size size) {
    _activePointers[event.pointer] = event.position;

    if (_activePointers.length == 1) {
      _isTwoFingerScrolling = false;
      _activePointerId = event.pointer;
      final local = _clampLocal(event.localPosition, size);

      if (widget.activeTool == DrawingTool.pen) {
        _liveStrokePoints.value = [StrokePoint(x: local.dx, y: local.dy)];
      } else if (widget.activeTool == DrawingTool.eraser) {
        _eraserCursor.value = local;
        widget.onEraseStart?.call();
        widget.onEraseMove?.call(local, _resolveWidth(size));
      }
    } else if (_activePointers.length >= 2) {
      // Two or more fingers -> seamlessly transition to document scrolling
      // and discard any accidental stroke or erase started by the first finger.
      if (!_isTwoFingerScrolling) {
        _isTwoFingerScrolling = true;
        _activePointerId = null;
        if (_liveStrokePoints.value.isNotEmpty) {
          _liveStrokePoints.value = const [];
        }
        if (_eraserCursor.value != null) {
          _eraserCursor.value = null;
        }
        if (widget.activeTool == DrawingTool.eraser) {
          widget.onEraseCancel?.call();
        }
      }
    }
  }

  void _handlePointerMove(PointerMoveEvent event, Size size) {
    final prevGlobal = _activePointers[event.pointer];
    _activePointers[event.pointer] = event.position;

    if (_isTwoFingerScrolling) {
      if (prevGlobal != null &&
          widget.scrollController != null &&
          widget.scrollController!.hasClients) {
        final dy =
            (event.position.dy - prevGlobal.dy) /
            _activePointers.length.clamp(1, 10);
        final pos = widget.scrollController!.position;
        final target = (widget.scrollController!.offset - dy).clamp(
          pos.minScrollExtent,
          pos.maxScrollExtent,
        );
        widget.scrollController!.jumpTo(target);
      }
      return;
    }

    if (event.pointer != _activePointerId) return;
    final local = _clampLocal(event.localPosition, size);

    if (widget.activeTool == DrawingTool.pen) {
      final current = _liveStrokePoints.value;
      final nextPoint = StrokePoint(x: local.dx, y: local.dy);
      if (current.isEmpty ||
          DrawingStroke.distanceBetween(current.last, nextPoint) >=
              _minPointDistance) {
        _liveStrokePoints.value = [...current, nextPoint];
      }
    } else if (widget.activeTool == DrawingTool.eraser) {
      _eraserCursor.value = local;
      widget.onEraseMove?.call(local, _resolveWidth(size));
    }
  }

  void _handlePointerUpOrCancel(
    PointerEvent event,
    Size size, {
    required bool isCancel,
  }) {
    _activePointers.remove(event.pointer);

    if (!_isTwoFingerScrolling && event.pointer == _activePointerId) {
      if (widget.activeTool == DrawingTool.pen) {
        final points = _liveStrokePoints.value;
        _liveStrokePoints.value = const [];
        if (!isCancel && points.isNotEmpty) {
          widget.onStrokeCompleted?.call(points, _resolveWidth(size));
        }
      } else if (widget.activeTool == DrawingTool.eraser) {
        _eraserCursor.value = null;
        if (isCancel) {
          widget.onEraseCancel?.call();
        } else {
          widget.onEraseEnd?.call();
        }
      }
      _activePointerId = null;
    }

    if (_activePointers.isEmpty) {
      _isTwoFingerScrolling = false;
      _activePointerId = null;
      if (_liveStrokePoints.value.isNotEmpty) {
        _liveStrokePoints.value = const [];
      }
      if (_eraserCursor.value != null) {
        _eraserCursor.value = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = parseHexColor(widget.activeColorHex);

    final paintingStack = Stack(
      fit: StackFit.expand,
      children: [
        // Layer A: Completed strokes (cached via RepaintBoundary)
        RepaintBoundary(
          child: CustomPaint(
            painter: _CompletedStrokesPainter(strokes: widget.strokes),
          ),
        ),
        // Layer B: Active stroke & eraser cursor (high-FPS isolated repaints)
        RepaintBoundary(
          child: CustomPaint(
            painter: _ActiveOverlayPainter(
              livePointsNotifier: _liveStrokePoints,
              eraserCursorNotifier: _eraserCursor,
              externalActivePoints: widget.externalActivePoints,
              activeColor: activeColor,
              activeWidth: widget.activeStrokeWidth,
              isDark: isDark,
            ),
          ),
        ),
      ],
    );

    if (!_capturesInput) {
      return IgnorePointer(ignoring: true, child: paintingStack);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final surfaceSize = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : widget.documentWidth,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 0.0,
        );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _handlePointerDown(e, surfaceSize),
          onPointerMove: (e) => _handlePointerMove(e, surfaceSize),
          onPointerUp: (e) =>
              _handlePointerUpOrCancel(e, surfaceSize, isCancel: false),
          onPointerCancel: (e) =>
              _handlePointerUpOrCancel(e, surfaceSize, isCancel: true),
          child: paintingStack,
        );
      },
    );
  }
}

void _drawSmoothStroke(
  Canvas canvas,
  List<Offset> offsets,
  Color color,
  double width,
) {
  if (offsets.isEmpty) return;

  final paint = Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;

  if (offsets.length == 1) {
    canvas.drawCircle(
      offsets.first,
      width / 2,
      paint..style = PaintingStyle.fill,
    );
    return;
  }

  if (offsets.length == 2) {
    canvas.drawLine(offsets[0], offsets[1], paint);
    return;
  }

  final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
  for (int i = 1; i < offsets.length - 1; i++) {
    final p0 = offsets[i];
    final p1 = offsets[i + 1];
    final midX = (p0.dx + p1.dx) / 2;
    final midY = (p0.dy + p1.dy) / 2;
    path.quadraticBezierTo(p0.dx, p0.dy, midX, midY);
  }
  path.lineTo(offsets.last.dx, offsets.last.dy);
  canvas.drawPath(path, paint);
}

class _CompletedStrokesPainter extends CustomPainter {
  const _CompletedStrokesPainter({required this.strokes});

  final List<DrawingStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final scaleX = stroke.horizontalScaleForWidth(size.width);
      final offsets = stroke.points
          .map((p) => Offset(p.x * scaleX, p.y))
          .toList(growable: false);
      _drawSmoothStroke(
        canvas,
        offsets,
        parseHexColor(stroke.colorHex),
        stroke.strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CompletedStrokesPainter oldDelegate) {
    return !identical(oldDelegate.strokes, strokes) ||
        oldDelegate.strokes.length != strokes.length;
  }
}

class _ActiveOverlayPainter extends CustomPainter {
  _ActiveOverlayPainter({
    required this.livePointsNotifier,
    required this.eraserCursorNotifier,
    required this.externalActivePoints,
    required this.activeColor,
    required this.activeWidth,
    required this.isDark,
  }) : super(
         repaint: Listenable.merge([livePointsNotifier, eraserCursorNotifier]),
       );

  final ValueNotifier<List<StrokePoint>> livePointsNotifier;
  final ValueNotifier<Offset?> eraserCursorNotifier;
  final List<StrokePoint> externalActivePoints;
  final Color activeColor;
  final double activeWidth;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final activePoints = livePointsNotifier.value.isNotEmpty
        ? livePointsNotifier.value
        : externalActivePoints;

    if (activePoints.isNotEmpty) {
      final offsets = activePoints
          .map((p) => Offset(p.x, p.y))
          .toList(growable: false);
      _drawSmoothStroke(canvas, offsets, activeColor, activeWidth);
    }

    final eraserPos = eraserCursorNotifier.value;
    if (eraserPos != null) {
      const radius = 18.0;
      final fillPaint = Paint()
        ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1)
        ..style = PaintingStyle.fill;
      final ringPaint = Paint()
        ..color = (isDark ? Colors.white70 : Colors.black54)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(eraserPos, radius, fillPaint);
      canvas.drawCircle(eraserPos, radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ActiveOverlayPainter oldDelegate) {
    return oldDelegate.activeColor != activeColor ||
        oldDelegate.activeWidth != activeWidth ||
        oldDelegate.isDark != isDark ||
        !identical(oldDelegate.externalActivePoints, externalActivePoints);
  }
}
