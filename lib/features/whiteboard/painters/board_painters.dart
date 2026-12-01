import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:math_expressions/math_expressions.dart';
import '../../../core/models/board_models.dart';

class BackgroundPainter extends CustomPainter {
  final BackgroundType type;
  final Matrix4 transform;

  BackgroundPainter({required this.type, required this.transform});

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = type == BackgroundType.black;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = isDark ? const Color(0xFF0B1120) : Colors.white,
    );

    if (type == BackgroundType.white || type == BackgroundType.black) return;

    final scale = transform.getMaxScaleOnAxis().clamp(0.2, 5.0);
    final tx = transform.storage[12];
    final ty = transform.storage[13];
    final step = 32.0 * scale;
    if (step < 6) return;

    final linePaint = Paint()
      ..color = const Color(0xFFCBD5E1).withOpacity(0.65)
      ..strokeWidth = 1.0;

    final startX = tx % step;
    final startY = ty % step;

    if (type == BackgroundType.grid || type == BackgroundType.engineering) {
      for (double x = startX; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
      }
      for (double y = startY; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      }
      if (type == BackgroundType.engineering) {
        final majorPaint = Paint()
          ..color = const Color(0xFF64748B).withOpacity(0.45)
          ..strokeWidth = 1.5;
        final majorStep = step * 5;
        for (double x = tx % majorStep; x < size.width; x += majorStep) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), majorPaint);
        }
        for (double y = ty % majorStep; y < size.height; y += majorStep) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), majorPaint);
        }
      }
    } else if (type == BackgroundType.lined) {
      final ruledPaint = Paint()
        ..color = const Color(0xFF93C5FD).withOpacity(0.6)
        ..strokeWidth = 1.1;
      for (double y = startY; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), ruledPaint);
      }
    } else if (type == BackgroundType.dotted) {
      final dotPaint = Paint()
        ..color = const Color(0xFF94A3B8).withOpacity(0.8)
        ..style = PaintingStyle.fill;
      for (double x = startX; x < size.width; x += step) {
        for (double y = startY; y < size.height; y += step) {
          canvas.drawCircle(Offset(x, y), 1.6, dotPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.transform != transform;
}

class ElementsPainter extends CustomPainter {
  final List<BoardElement> elements;
  final Set<String> selectedIds;
  final Map<String, ui.Image> loadedImages;
  final String searchQuery;

  ElementsPainter({
    required this.elements,
    required this.selectedIds,
    required this.loadedImages,
    this.searchQuery = '',
  });

  @override
  void paint(Canvas canvas, Size size) {
    // First draw MindMap connector lines behind nodes
    final mindMapNodes = <String, MindMapNodeElement>{};
    for (final el in elements) {
      if (el is MindMapNodeElement) mindMapNodes[el.id] = el;
    }
    for (final node in mindMapNodes.values) {
      if (node.parentId != null && mindMapNodes.containsKey(node.parentId)) {
        final parent = mindMapNodes[node.parentId]!;
        final pCenter = parent.bounds.center;
        final cCenter = node.bounds.center;
        final connPaint = Paint()
          ..color = Color(node.colorValue).withOpacity(0.7)
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke;
        final path = Path()
          ..moveTo(pCenter.dx, pCenter.dy)
          ..cubicTo(
            (pCenter.dx + cCenter.dx) / 2,
            pCenter.dy,
            (pCenter.dx + cCenter.dx) / 2,
            cCenter.dy,
            cCenter.dx,
            cCenter.dy,
          );
        canvas.drawPath(path, connPaint);
      }
    }

    for (final el in elements) {
      canvas.save();
      canvas.translate(el.translation.dx, el.translation.dy);
      if (el.rotation != 0) {
        final c = el.bounds.center - el.translation;
        canvas.translate(c.dx, c.dy);
        canvas.rotate(el.rotation);
        canvas.translate(-c.dx, -c.dy);
      }

      if (el is StrokeElement) {
        drawStroke(canvas, el);
      } else if (el is ShapeElement) {
        drawShape(canvas, el);
      } else if (el is TextElement) {
        _drawText(canvas, el);
      } else if (el is ImageElement) {
        _drawImage(canvas, el);
      } else if (el is TableElement) {
        _drawTable(canvas, el);
      } else if (el is MindMapNodeElement) {
        _drawMindMapNode(canvas, el);
      } else if (el is FunctionPlotElement) {
        _drawFunctionPlot(canvas, el);
      } else if (el is FlashcardElement) {
        _drawFlashcard(canvas, el);
      } else if (el is MediaElement) {
        _drawMediaCard(canvas, el);
      }

      canvas.restore();

      // Highlight search match
      if (searchQuery.isNotEmpty &&
          el is TextElement &&
          el.text.toLowerCase().contains(searchQuery.toLowerCase())) {
        canvas.drawRect(
          el.bounds.inflate(4),
          Paint()
            ..color = Colors.amber.withOpacity(0.35)
            ..style = PaintingStyle.fill,
        );
      }

      // Draw selection frame
      if (selectedIds.contains(el.id)) {
        final rect = el.bounds.inflate(6);
        final selPaint = Paint()
          ..color = el.isLocked ? Colors.orange : const Color(0xFF2563EB)
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke;
        canvas.drawRect(rect, selPaint);

        // Corner handles
        final handlePaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
        for (final corner in [
          rect.topLeft,
          rect.topRight,
          rect.bottomLeft,
          rect.bottomRight,
        ]) {
          canvas.drawCircle(corner, 5, handlePaint);
          canvas.drawCircle(corner, 5, selPaint);
        }
      }
    }
  }

  static void drawStroke(Canvas canvas, StrokeElement s) {
    if (s.points.isEmpty) return;
    final color = Color(s.colorValue).withOpacity(s.opacity);

    if (s.penType == PenType.neon) {
      final glowPaint = Paint()
        ..color = color.withOpacity(0.45)
        ..strokeWidth = s.strokeWidth * 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      final corePaint = Paint()
        ..color = Colors.white.withOpacity(0.95)
        ..strokeWidth = s.strokeWidth * 0.85
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = _buildSmoothPath(s.points);
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(path, corePaint);
      return;
    }

    if (s.penType == PenType.arabicCalligraphy) {
      // Angled 45-degree nib simulation
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      final nibW = s.strokeWidth * 1.8;
      final nibH = s.strokeWidth * 0.45;
      for (int i = 0; i < s.points.length; i++) {
        final p = s.points[i];
        canvas.save();
        canvas.translate(p.x, p.y);
        canvas.rotate(-math.pi / 4);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: nibW, height: nibH),
          paint,
        );
        canvas.restore();
      }
      return;
    }

    if (s.penType == PenType.ink && s.points.length > 1) {
      // Pressure-sensitive variable-width segments
      final paint = Paint()
        ..color = color
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (int i = 1; i < s.points.length; i++) {
        final prev = s.points[i - 1];
        final curr = s.points[i];
        final pFactor = ((prev.pressure + curr.pressure) / 2).clamp(0.25, 1.5);
        paint.strokeWidth = s.strokeWidth * pFactor * 1.4;
        canvas.drawLine(prev.offset, curr.offset, paint);
      }
      return;
    }

    final paint = Paint()
      ..color = s.penType == PenType.pencil ? color.withOpacity(0.75) : color
      ..strokeWidth = s.strokeWidth
      ..strokeCap = s.penType == PenType.highlighter
          ? StrokeCap.square
          : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (s.points.length == 1) {
      canvas.drawCircle(s.points.first.offset, s.strokeWidth / 2,
          paint..style = PaintingStyle.fill);
    } else {
      canvas.drawPath(_buildSmoothPath(s.points), paint);
    }
  }

  static Path _buildSmoothPath(List<BoardPoint> pts) {
    final path = Path()..moveTo(pts.first.x, pts.first.y);
    for (int i = 1; i < pts.length - 1; i++) {
      final midX = (pts[i].x + pts[i + 1].x) / 2;
      final midY = (pts[i].y + pts[i + 1].y) / 2;
      path.quadraticBezierTo(pts[i].x, pts[i].y, midX, midY);
    }
    if (pts.length > 1) {
      path.lineTo(pts.last.x, pts.last.y);
    }
    return path;
  }

  static void drawShape(Canvas canvas, ShapeElement s) {
    final strokePaint = Paint()
      ..color = Color(s.strokeColorValue).withOpacity(s.opacity)
      ..strokeWidth = s.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    Paint? fillPaint;
    if (s.fillColorValue != null) {
      fillPaint = Paint()
        ..color = Color(s.fillColorValue!).withOpacity(s.opacity * 0.35)
        ..style = PaintingStyle.fill;
    }

    final rect = Rect.fromPoints(s.start, s.end);
    switch (s.shapeType) {
      case ShapeType.line:
        canvas.drawLine(s.start, s.end, strokePaint);
        break;
      case ShapeType.arrowSingle:
        _drawArrow(canvas, s.start, s.end, strokePaint, doubleHeaded: false);
        break;
      case ShapeType.arrowDouble:
        _drawArrow(canvas, s.start, s.end, strokePaint, doubleHeaded: true);
        break;
      case ShapeType.rectangle:
      case ShapeType.square:
      case ShapeType.flowchartProcess:
        if (fillPaint != null) canvas.drawRect(rect, fillPaint);
        canvas.drawRect(rect, strokePaint);
        break;
      case ShapeType.flowchartStartEnd:
        final rrect = RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));
        if (fillPaint != null) canvas.drawRRect(rrect, fillPaint);
        canvas.drawRRect(rrect, strokePaint);
        break;
      case ShapeType.flowchartDecision:
        final path = Path()
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.center.dy)
          ..lineTo(rect.center.dx, rect.bottom)
          ..lineTo(rect.left, rect.center.dy)
          ..close();
        if (fillPaint != null) canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
        break;
      case ShapeType.circle:
      case ShapeType.ellipse:
        if (fillPaint != null) canvas.drawOval(rect, fillPaint);
        canvas.drawOval(rect, strokePaint);
        break;
      case ShapeType.triangle:
        final path = Path()
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.bottom)
          ..lineTo(rect.left, rect.bottom)
          ..close();
        if (fillPaint != null) canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
        break;
      case ShapeType.polygon:
        final path = _regularPolygon(rect.center, math.min(rect.width, rect.height) / 2, 6);
        if (fillPaint != null) canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
        break;
      case ShapeType.arc:
        canvas.drawArc(rect, 0, math.pi, false, strokePaint);
        break;
      case ShapeType.coordinateAxes:
        _drawArrow(canvas, Offset(rect.left, rect.center.dy), Offset(rect.right, rect.center.dy), strokePaint);
        _drawArrow(canvas, Offset(rect.center.dx, rect.bottom), Offset(rect.center.dx, rect.top), strokePaint);
        break;
      case ShapeType.physicsResistor:
        _drawResistor(canvas, rect, strokePaint);
        break;
      case ShapeType.physicsBattery:
        _drawBattery(canvas, rect, strokePaint);
        break;
      case ShapeType.physicsCapacitor:
        _drawCapacitor(canvas, rect, strokePaint);
        break;
      case ShapeType.physicsSwitch:
        _drawSwitch(canvas, rect, strokePaint);
        break;
      case ShapeType.physicsLamp:
        canvas.drawOval(rect, strokePaint);
        canvas.drawLine(rect.topLeft + Offset(rect.width * 0.2, rect.height * 0.2),
            rect.bottomRight - Offset(rect.width * 0.2, rect.height * 0.2), strokePaint);
        canvas.drawLine(rect.topRight + Offset(-rect.width * 0.2, rect.height * 0.2),
            rect.bottomLeft + Offset(rect.width * 0.2, -rect.height * 0.2), strokePaint);
        break;
    }

    if (s.label != null && s.label!.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: s.label,
          style: TextStyle(color: Color(s.strokeColorValue), fontSize: 14),
        ),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: rect.width);
      tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  static void _drawArrow(Canvas canvas, Offset a, Offset b, Paint paint,
      {bool doubleHeaded = false}) {
    canvas.drawLine(a, b, paint);
    _drawArrowHead(canvas, a, b, paint);
    if (doubleHeaded) _drawArrowHead(canvas, b, a, paint);
  }

  static void _drawArrowHead(Canvas canvas, Offset from, Offset to, Paint paint) {
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    const headLen = 14.0;
    const headAngle = 0.48;
    final p1 = Offset(
      to.dx - headLen * math.cos(angle - headAngle),
      to.dy - headLen * math.sin(angle - headAngle),
    );
    final p2 = Offset(
      to.dx - headLen * math.cos(angle + headAngle),
      to.dy - headLen * math.sin(angle + headAngle),
    );
    canvas.drawLine(to, p1, paint);
    canvas.drawLine(to, p2, paint);
  }

  static Path _regularPolygon(Offset center, double radius, int sides) {
    final path = Path();
    for (int i = 0; i < sides; i++) {
      final a = (2 * math.pi * i / sides) - math.pi / 2;
      final pt = Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  static void _drawResistor(Canvas canvas, Rect r, Paint p) {
    final cy = r.center.dy;
    final path = Path()..moveTo(r.left, cy);
    final zigStart = r.left + r.width * 0.2;
    final zigEnd = r.right - r.width * 0.2;
    final step = (zigEnd - zigStart) / 6;
    path.lineTo(zigStart, cy);
    for (int i = 0; i < 6; i++) {
      final x = zigStart + step * (i + 0.5);
      final y = i.isEven ? r.top : r.bottom;
      path.lineTo(x, y);
    }
    path.lineTo(zigEnd, cy);
    path.lineTo(r.right, cy);
    canvas.drawPath(path, p);
  }

  static void _drawBattery(Canvas canvas, Rect r, Paint p) {
    final cy = r.center.dy;
    final cx = r.center.dx;
    canvas.drawLine(Offset(r.left, cy), Offset(cx - 8, cy), p);
    canvas.drawLine(Offset(cx - 8, r.top), Offset(cx - 8, r.bottom), p);
    canvas.drawLine(Offset(cx + 8, r.top + r.height * 0.25),
        Offset(cx + 8, r.bottom - r.height * 0.25), p);
    canvas.drawLine(Offset(cx + 8, cy), Offset(r.right, cy), p);
  }

  static void _drawCapacitor(Canvas canvas, Rect r, Paint p) {
    final cy = r.center.dy;
    final cx = r.center.dx;
    canvas.drawLine(Offset(r.left, cy), Offset(cx - 6, cy), p);
    canvas.drawLine(Offset(cx - 6, r.top), Offset(cx - 6, r.bottom), p);
    canvas.drawLine(Offset(cx + 6, r.top), Offset(cx + 6, r.bottom), p);
    canvas.drawLine(Offset(cx + 6, cy), Offset(r.right, cy), p);
  }

  static void _drawSwitch(Canvas canvas, Rect r, Paint p) {
    final cy = r.center.dy;
    final leftPt = Offset(r.left + r.width * 0.25, cy);
    final rightPt = Offset(r.right - r.width * 0.25, cy);
    canvas.drawLine(Offset(r.left, cy), leftPt, p);
    canvas.drawLine(leftPt, Offset(rightPt.dx - 4, r.top), p);
    canvas.drawLine(rightPt, Offset(r.right, cy), p);
  }

  void _drawText(Canvas canvas, TextElement t) {
    final displayText = t.isMathEquation ? '∑ ${t.text}' : t.text;
    final tp = TextPainter(
      text: TextSpan(
        text: displayText,
        style: TextStyle(
          color: Color(t.colorValue),
          fontSize: t.fontSize,
          fontWeight: t.isBold ? FontWeight.bold : FontWeight.normal,
          fontStyle: t.isItalic ? FontStyle.italic : FontStyle.normal,
          decoration:
              t.isUnderline ? TextDecoration.underline : TextDecoration.none,
          height: t.lineHeight,
        ),
      ),
      textDirection: t.isRtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout(maxWidth: t.size.width);

    if (t.isMathEquation) {
      final box = Rect.fromLTWH(
        t.position.dx - 8,
        t.position.dy - 6,
        math.max(t.size.width, tp.width + 16),
        tp.height + 12,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()..color = const Color(0xFFEFF6FF),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()
          ..color = const Color(0xFF93C5FD)
          ..style = PaintingStyle.stroke,
      );
    }
    tp.paint(canvas, t.position);
  }

  void _drawImage(Canvas canvas, ImageElement img) {
    final rect = Rect.fromLTWH(
      img.position.dx,
      img.position.dy,
      img.size.width * img.scale,
      img.size.height * img.scale,
    );
    final uiImg = loadedImages[img.imagePath];
    if (uiImg != null) {
      final src = img.cropRect ??
          Rect.fromLTWH(0, 0, uiImg.width.toDouble(), uiImg.height.toDouble());
      canvas.drawImageRect(
        uiImg,
        src,
        rect,
        Paint()..color = Colors.white.withOpacity(img.opacity),
      );
    } else {
      canvas.drawRect(rect, Paint()..color = const Color(0xFFE2E8F0));
      final tp = TextPainter(
        text: TextSpan(
          text: img.sourceDocumentName ?? 'صورة',
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
        ),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: rect.width - 12);
      tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawTable(Canvas canvas, TableElement tbl) {
    final borderPaint = Paint()
      ..color = Color(tbl.borderColorValue)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final headerPaint = Paint()
      ..color = Color(tbl.headerColorValue).withOpacity(0.15)
      ..style = PaintingStyle.fill;

    for (int r = 0; r < tbl.rows; r++) {
      for (int c = 0; c < tbl.cols; c++) {
        final cellRect = Rect.fromLTWH(
          tbl.position.dx + c * tbl.cellWidth,
          tbl.position.dy + r * tbl.cellHeight,
          tbl.cellWidth,
          tbl.cellHeight,
        );
        if (r == 0) canvas.drawRect(cellRect, headerPaint);
        canvas.drawRect(cellRect, borderPaint);
        final val = (r < tbl.cells.length && c < tbl.cells[r].length)
            ? tbl.cells[r][c]
            : '';
        if (val.isNotEmpty) {
          final tp = TextPainter(
            text: TextSpan(
              text: val,
              style: TextStyle(
                color: const Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: r == 0 ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            textDirection: TextDirection.rtl,
            maxLines: 1,
            ellipsis: '...',
          )..layout(maxWidth: tbl.cellWidth - 8);
          tp.paint(canvas, cellRect.center - Offset(tp.width / 2, tp.height / 2));
        }
      }
    }
  }

  void _drawMindMapNode(Canvas canvas, MindMapNodeElement node) {
    final rect = Rect.fromLTWH(
      node.position.dx,
      node.position.dy,
      node.size.width,
      node.size.height,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    canvas.drawRRect(rrect, Paint()..color = Color(node.colorValue));
    final tp = TextPainter(
      text: TextSpan(
        text: node.text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: node.size.width - 16);
    tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawFunctionPlot(Canvas canvas, FunctionPlotElement plot) {
    final rect = Rect.fromLTWH(
      plot.position.dx,
      plot.position.dy,
      plot.size.width,
      plot.size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke,
    );

    // Axes
    final cx = rect.left + rect.width * (-plot.xMin / (plot.xMax - plot.xMin));
    final cy = rect.top + rect.height * (plot.yMax / (plot.yMax - plot.yMin));
    final axisPaint = Paint()
      ..color = const Color(0xFF475569)
      ..strokeWidth = 1.5;
    if (cy >= rect.top && cy <= rect.bottom) {
      canvas.drawLine(Offset(rect.left, cy), Offset(rect.right, cy), axisPaint);
    }
    if (cx >= rect.left && cx <= rect.right) {
      canvas.drawLine(Offset(cx, rect.top), Offset(cx, rect.bottom), axisPaint);
    }

    // Evaluate & plot f(x)
    try {
      final parser = Parser();
      final exp = parser.parse(plot.expression);
      final cm = ContextModel();
      final path = Path();
      bool started = false;
      const samples = 120;
      for (int i = 0; i <= samples; i++) {
        final x = plot.xMin + (plot.xMax - plot.xMin) * (i / samples);
        cm.bindVariableName('x', Number(x));
        final y = (exp.evaluate(EvaluationType.REAL, cm) as num).toDouble();
        if (y.isNaN || y.isInfinite) {
          started = false;
          continue;
        }
        final px = rect.left + ((x - plot.xMin) / (plot.xMax - plot.xMin)) * rect.width;
        final py = rect.bottom - ((y - plot.yMin) / (plot.yMax - plot.yMin)) * rect.height;
        if (py < rect.top || py > rect.bottom) {
          started = false;
          continue;
        }
        if (!started) {
          path.moveTo(px, py);
          started = true;
        } else {
          path.lineTo(px, py);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Color(plot.lineColorValue)
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke,
      );
    } catch (_) {}

    final tp = TextPainter(
      text: TextSpan(
        text: 'f(x) = ${plot.expression}',
        style: TextStyle(
          color: Color(plot.lineColorValue),
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width - 12);
    tp.paint(canvas, rect.topLeft + const Offset(8, 6));
  }

  void _drawFlashcard(Canvas canvas, FlashcardElement card) {
    final rect = Rect.fromLTWH(
      card.position.dx,
      card.position.dy,
      card.size.width,
      card.size.height,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    canvas.drawRRect(
      rrect,
      Paint()..color = card.isFlipped ? const Color(0xFFD1FAE5) : Color(card.colorValue),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = card.isFlipped ? const Color(0xFF10B981) : const Color(0xFFF59E0B)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke,
    );
    final label = card.isFlipped ? 'الإجابة:\n${card.answer}' : 'سؤال:\n${card.question}';
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: rect.width - 20);
    tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawMediaCard(Canvas canvas, MediaElement media) {
    final rect = Rect.fromLTWH(
      media.position.dx,
      media.position.dy,
      media.size.width,
      media.size.height,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF1E293B));
    final tp = TextPainter(
      text: TextSpan(
        text: '▶ ${media.mediaType.toUpperCase()}: ${media.title}',
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: rect.width - 20);
    tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant ElementsPainter oldDelegate) => true;
}

class ActiveStrokePainter extends CustomPainter {
  final List<BoardPoint> activePoints;
  final ShapeElement? previewShape;
  final Color color;
  final double strokeWidth;
  final double opacity;
  final PenType penType;

  ActiveStrokePainter({
    required this.activePoints,
    this.previewShape,
    required this.color,
    required this.strokeWidth,
    required this.opacity,
    required this.penType,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (activePoints.isNotEmpty) {
      ElementsPainter.drawStroke(
        canvas,
        StrokeElement(
          id: 'active',
          points: activePoints,
          colorValue: color.value,
          strokeWidth: strokeWidth,
          opacity: penType == PenType.highlighter ? 0.35 : opacity,
          penType: penType,
        ),
      );
    }
    if (previewShape != null) {
      ElementsPainter.drawShape(canvas, previewShape!);
    }
  }

  @override
  bool shouldRepaint(covariant ActiveStrokePainter oldDelegate) => true;
}

class OverlayToolsPainter extends CustomPainter {
  final List<Offset> laserTrail;
  final bool showRuler;
  final Offset rulerPos;
  final double rulerAngle;
  final bool showProtractor;
  final Offset protractorPos;
  final bool showCompass;
  final Offset compassCenter;
  final double compassRadius;
  final bool spotlightEnabled;
  final Offset spotlightCenter;
  final double spotlightRadius;
  final bool curtainEnabled;
  final double curtainFraction;

  OverlayToolsPainter({
    required this.laserTrail,
    required this.showRuler,
    required this.rulerPos,
    required this.rulerAngle,
    required this.showProtractor,
    required this.protractorPos,
    required this.showCompass,
    required this.compassCenter,
    required this.compassRadius,
    required this.spotlightEnabled,
    required this.spotlightCenter,
    required this.spotlightRadius,
    required this.curtainEnabled,
    required this.curtainFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Laser pointer trail
    if (laserTrail.length > 1) {
      for (int i = 1; i < laserTrail.length; i++) {
        final t = i / laserTrail.length;
        canvas.drawLine(
          laserTrail[i - 1],
          laserTrail[i],
          Paint()
            ..color = Colors.redAccent.withOpacity(t)
            ..strokeWidth = 6.0 * t
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawCircle(
        laserTrail.last,
        7,
        Paint()..color = Colors.red,
      );
    }

    // Digital Ruler
    if (showRuler) {
      canvas.save();
      canvas.translate(rulerPos.dx, rulerPos.dy);
      canvas.rotate(rulerAngle);
      const rRect = Rect.fromLTWH(0, 0, 360, 54);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rRect, const Radius.circular(6)),
        Paint()..color = const Color(0xFFFEF08A).withOpacity(0.85),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rRect, const Radius.circular(6)),
        Paint()
          ..color = const Color(0xFFCA8A04)
          ..style = PaintingStyle.stroke,
      );
      for (int i = 0; i <= 36; i++) {
        final x = i * 10.0;
        final h = i % 5 == 0 ? 16.0 : 8.0;
        canvas.drawLine(Offset(x, 0), Offset(x, h),
            Paint()..color = const Color(0xFF713F12)..strokeWidth = 1.2);
      }
      canvas.restore();
    }

    // Digital Protractor
    if (showProtractor) {
      canvas.save();
      canvas.translate(protractorPos.dx, protractorPos.dy);
      const radius = 120.0;
      const rect = Rect.fromLTRB(-radius, -radius, radius, radius);
      canvas.drawArc(
        rect,
        math.pi,
        math.pi,
        true,
        Paint()..color = const Color(0xFFBAE6FD).withOpacity(0.55),
      );
      canvas.drawArc(
        rect,
        math.pi,
        math.pi,
        true,
        Paint()
          ..color = const Color(0xFF0284C7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      for (int deg = 0; deg <= 180; deg += 15) {
        final rad = math.pi + deg * math.pi / 180;
        final p1 = Offset(math.cos(rad) * radius, math.sin(rad) * radius);
        final p2 = Offset(math.cos(rad) * (radius - 12), math.sin(rad) * (radius - 12));
        canvas.drawLine(p1, p2, Paint()..color = const Color(0xFF0369A1));
      }
      canvas.restore();
    }

    // Digital Compass
    if (showCompass) {
      canvas.drawCircle(
        compassCenter,
        compassRadius,
        Paint()
          ..color = const Color(0xFF6366F1).withOpacity(0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(compassCenter, 5, Paint()..color = const Color(0xFF4F46E5));
    }

    // Spotlight
    if (spotlightEnabled) {
      final path = Path()
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: spotlightCenter, radius: spotlightRadius))
        ..fillType = PathFillType.evenOdd;
      canvas.drawPath(
        path,
        Paint()..color = Colors.black.withOpacity(0.75),
      );
    }

    // Digital Curtain
    if (curtainEnabled) {
      final top = size.height * curtainFraction;
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, size.height),
        Paint()..color = const Color(0xFF0F172A).withOpacity(0.95),
      );
      canvas.drawLine(
        Offset(0, top),
        Offset(size.width, top),
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant OverlayToolsPainter oldDelegate) => true;
}
