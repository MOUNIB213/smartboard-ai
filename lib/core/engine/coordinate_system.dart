import 'dart:math' as math;
import 'package:flutter/material.dart';

class CoordinateSystem {
  final Matrix4 matrix;

  CoordinateSystem([Matrix4? initial])
      : matrix = initial ?? Matrix4.identity();

  double get scale => matrix.getMaxScaleOnAxis();

  Offset get translation => Offset(matrix.storage[12], matrix.storage[13]);

  Offset screenToWorld(Offset screenPoint) {
    final inverted = Matrix4.inverted(matrix);
    return MatrixUtils.transformPoint(inverted, screenPoint);
  }

  Offset worldToScreen(Offset worldPoint) {
    return MatrixUtils.transformPoint(matrix, worldPoint);
  }

  Rect worldRectToScreen(Rect worldRect) {
    return MatrixUtils.transformRect(matrix, worldRect);
  }

  static Offset snapToGrid(Offset point, double gridSize) {
    return Offset(
      (point.dx / gridSize).round() * gridSize,
      (point.dy / gridSize).round() * gridSize,
    );
  }

  static Offset snapToRuler({
    required Offset point,
    required Offset rulerOrigin,
    required double rulerAngleRad,
    double snapThreshold = 22.0,
  }) {
    final dx = point.dx - rulerOrigin.dx;
    final dy = point.dy - rulerOrigin.dy;
    final cosA = math.cos(rulerAngleRad);
    final sinA = math.sin(rulerAngleRad);
    final along = dx * cosA + dy * sinA;
    final perp = -dx * sinA + dy * cosA;
    if (perp.abs() <= snapThreshold) {
      return Offset(
        rulerOrigin.dx + along * cosA,
        rulerOrigin.dy + along * sinA,
      );
    }
    return point;
  }
}
