import 'dart:math' as math;
import 'dart:ui';
import '../models/board_models.dart';

class RecognizedShapeResult {
  final ShapeType shapeType;
  final Offset start;
  final Offset end;
  final double confidence;

  const RecognizedShapeResult({
    required this.shapeType,
    required this.start,
    required this.end,
    required this.confidence,
  });
}

/// Pure-Dart geometric shape recognizer for Smart Pen.
/// Classifies freehand strokes into Line, Circle, Ellipse, Rectangle/Square, or Triangle.
class ShapeRecognizer {
  static RecognizedShapeResult? recognize(List<BoardPoint> points) {
    if (points.length < 6) return null;

    double minX = points.first.x, maxX = points.first.x;
    double minY = points.first.y, maxY = points.first.y;
    double pathLength = 0.0;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
      if (i > 0) {
        pathLength += (p.offset - points[i - 1].offset).distance;
      }
    }

    final width = maxX - minX;
    final height = maxY - minY;
    final diag = _hypot(width, height);
    if (diag < 20 || pathLength < 20) return null;

    final first = points.first.offset;
    final last = points.last.offset;
    final directDist = (last - first).distance;

    // 1. Check straight line: direct distance close to path length
    if (directDist / pathLength > 0.90) {
      return RecognizedShapeResult(
        shapeType: ShapeType.line,
        start: first,
        end: last,
        confidence: directDist / pathLength,
      );
    }

    // 2. Check closed shape
    final closureRatio = directDist / diag;
    if (closureRatio > 0.35) {
      // Open curve, not a closed geometric shape
      return null;
    }

    // Center & radial variance for circle/ellipse
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    final rx = width / 2;
    final ry = height / 2;
    if (rx < 5 || ry < 5) return null;

    double ellipseErrSum = 0.0;
    for (final p in points) {
      final nx = (p.x - center.dx) / rx;
      final ny = (p.y - center.dy) / ry;
      final r = _hypot(nx, ny);
      ellipseErrSum += (r - 1.0).abs();
    }
    final meanEllipseErr = ellipseErrSum / points.length;

    // Simplify polygon using Douglas-Peucker
    final simplified = _douglasPeucker(
      points.map((e) => e.offset).toList(),
      diag * 0.06,
    );

    if (meanEllipseErr < 0.14 && simplified.length >= 6) {
      final aspect = math.min(rx, ry) / math.max(rx, ry);
      if (aspect > 0.84) {
        final r = (rx + ry) / 2;
        return RecognizedShapeResult(
          shapeType: ShapeType.circle,
          start: Offset(center.dx - r, center.dy - r),
          end: Offset(center.dx + r, center.dy + r),
          confidence: 1.0 - meanEllipseErr,
        );
      } else {
        return RecognizedShapeResult(
          shapeType: ShapeType.ellipse,
          start: Offset(minX, minY),
          end: Offset(maxX, maxY),
          confidence: 1.0 - meanEllipseErr,
        );
      }
    }

    // 3. Triangle (3 vertices -> 4 points closed)
    if (simplified.length == 4 || simplified.length == 3) {
      return RecognizedShapeResult(
        shapeType: ShapeType.triangle,
        start: Offset(minX, minY),
        end: Offset(maxX, maxY),
        confidence: 0.85,
      );
    }

    // 4. Rectangle / Square (4 vertices -> 5 points closed)
    if (simplified.length >= 5 && simplified.length <= 6) {
      final aspect = math.min(width, height) / math.max(width, height);
      return RecognizedShapeResult(
        shapeType: aspect > 0.88 ? ShapeType.square : ShapeType.rectangle,
        start: Offset(minX, minY),
        end: Offset(maxX, maxY),
        confidence: 0.82,
      );
    }

    return null;
  }

  static List<Offset> _douglasPeucker(List<Offset> pts, double epsilon) {
    if (pts.length < 3) return pts;
    double maxDist = 0;
    int index = 0;
    final start = pts.first;
    final end = pts.last;

    for (int i = 1; i < pts.length - 1; i++) {
      final d = _perpDistance(pts[i], start, end);
      if (d > maxDist) {
        maxDist = d;
        index = i;
      }
    }

    if (maxDist > epsilon) {
      final left = _douglasPeucker(pts.sublist(0, index + 1), epsilon);
      final right = _douglasPeucker(pts.sublist(index), epsilon);
      return [...left.sublist(0, left.length - 1), ...right];
    } else {
      return [start, end];
    }
  }

  static double _hypot(double a, double b) => math.sqrt(a * a + b * b);

  static double _perpDistance(Offset p, Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final mag = _hypot(dx, dy);
    if (mag == 0) return (p - a).distance;
    return ((p.dx - a.dx) * dy - (p.dy - a.dy) * dx).abs() / mag;
  }
}
