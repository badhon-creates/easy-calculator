import 'dart:math' as math;

/// Active tool when freehand drawing mode is enabled in Math Notes.
enum DrawingTool { pen, eraser, scroll }

/// Coordinate point in a freehand drawing stroke (document logical coordinates).
class StrokePoint {
  const StrokePoint({required this.x, required this.y});

  final double x;
  final double y;

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory StrokePoint.fromJson(Map<String, dynamic> json) {
    return StrokePoint(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StrokePoint &&
          runtimeType == other.runtimeType &&
          (x - other.x).abs() < 0.001 &&
          (y - other.y).abs() < 0.001;

  @override
  int get hashCode => Object.hash(x.roundToDouble(), y.roundToDouble());
}

/// A continuous freehand drawing stroke with points, color, stroke width,
/// and optional document reference width for responsive positioning across
/// screen sizes and orientations.
class DrawingStroke {
  const DrawingStroke({
    required this.points,
    required this.colorHex,
    this.strokeWidth = 3.0,
    this.referenceWidth,
  });

  final List<StrokePoint> points;
  final String colorHex;
  final double strokeWidth;

  /// Logical width of the note content area when the stroke was created.
  /// Nullable for full backward compatibility with previously saved notes.
  final double? referenceWidth;

  /// Maximum X coordinate among all points in this stroke (0 if empty).
  double get maxX {
    if (points.isEmpty) return 0.0;
    double value = points.first.x;
    for (int i = 1; i < points.length; i++) {
      if (points[i].x > value) value = points[i].x;
    }
    return value;
  }

  /// Maximum Y coordinate among all points in this stroke (0 if empty).
  double get maxY {
    if (points.isEmpty) return 0.0;
    double value = points.first.y;
    for (int i = 1; i < points.length; i++) {
      if (points[i].y > value) value = points[i].y;
    }
    return value;
  }

  /// Resolves horizontal scale factor for displaying this stroke on a document
  /// surface of [currentWidth].
  ///
  /// Preserves exact 1:1 alignment with left-aligned text whenever the stroke
  /// fits within [currentWidth]. When viewed on a narrower screen where the
  /// stroke would otherwise overflow horizontally, scales X proportionally so
  /// the entire drawing remains visible without clipping.
  double horizontalScaleForWidth(double currentWidth) {
    if (currentWidth <= 0 || points.isEmpty) return 1.0;
    final strokeMaxX = maxX;
    if (strokeMaxX <= currentWidth) {
      return 1.0;
    }
    final ref = referenceWidth;
    if (ref != null && ref > currentWidth) {
      final candidate = currentWidth / ref;
      if (strokeMaxX * candidate <= currentWidth) {
        return candidate;
      }
    }
    return (currentWidth - 4.0).clamp(1.0, currentWidth) / strokeMaxX;
  }

  /// Maps a point of this stroke into display coordinates for [currentWidth].
  StrokePoint resolvePoint(StrokePoint point, {required double currentWidth}) {
    final scaleX = horizontalScaleForWidth(currentWidth);
    if (scaleX == 1.0) return point;
    return StrokePoint(x: point.x * scaleX, y: point.y);
  }

  /// Returns true if an eraser circle at ([ex], [ey]) with [eraserRadius]
  /// intersects this stroke when rendered at [currentWidth].
  bool hitsEraser(
    double ex,
    double ey, {
    double eraserRadius = 18.0,
    required double currentWidth,
  }) {
    if (points.isEmpty) return false;
    final threshold = eraserRadius + (strokeWidth / 2.0);
    final thresholdSq = threshold * threshold;
    final scaleX = horizontalScaleForWidth(currentWidth);

    if (points.length == 1) {
      final px = points.first.x * scaleX;
      final py = points.first.y;
      final dx = ex - px;
      final dy = ey - py;
      return (dx * dx + dy * dy) <= thresholdSq;
    }

    for (int i = 0; i < points.length - 1; i++) {
      final ax = points[i].x * scaleX;
      final ay = points[i].y;
      final bx = points[i + 1].x * scaleX;
      final by = points[i + 1].y;
      if (_distanceToSegmentSquared(ex, ey, ax, ay, bx, by) <= thresholdSq) {
        return true;
      }
    }
    return false;
  }

  static double _distanceToSegmentSquared(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSq = dx * dx + dy * dy;
    if (lengthSq == 0.0) {
      final ddx = px - ax;
      final ddy = py - ay;
      return ddx * ddx + ddy * ddy;
    }
    final t = (((px - ax) * dx + (py - ay) * dy) / lengthSq).clamp(0.0, 1.0);
    final projX = ax + t * dx;
    final projY = ay + t * dy;
    final ddx = px - projX;
    final ddy = py - projY;
    return ddx * ddx + ddy * ddy;
  }

  Map<String, dynamic> toJson() => {
    'points': points.map((p) => p.toJson()).toList(),
    'colorHex': colorHex,
    'strokeWidth': strokeWidth,
    if (referenceWidth != null) 'referenceWidth': referenceWidth,
  };

  factory DrawingStroke.fromJson(Map<String, dynamic> json) {
    return DrawingStroke(
      points: (json['points'] as List<dynamic>? ?? [])
          .map((p) => StrokePoint.fromJson(p as Map<String, dynamic>))
          .toList(),
      colorHex: json['colorHex'] as String? ?? '#64AFFA',
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 3.0,
      referenceWidth: (json['referenceWidth'] as num?)?.toDouble(),
    );
  }

  DrawingStroke copyWith({
    List<StrokePoint>? points,
    String? colorHex,
    double? strokeWidth,
    double? referenceWidth,
  }) {
    return DrawingStroke(
      points: points ?? this.points,
      colorHex: colorHex ?? this.colorHex,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      referenceWidth: referenceWidth ?? this.referenceWidth,
    );
  }

  /// Helper computing Euclidean distance between two stroke points.
  static double distanceBetween(StrokePoint a, StrokePoint b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}
