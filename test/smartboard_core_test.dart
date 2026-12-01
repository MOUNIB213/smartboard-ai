import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboard_ai/core/engine/coordinate_system.dart';
import 'package:smartboard_ai/core/engine/shape_recognizer.dart';
import 'package:smartboard_ai/core/engine/undo_redo_manager.dart';
import 'package:smartboard_ai/core/models/board_models.dart';

void main() {
  group('ShapeRecognizer Tests', () {
    test('Recognizes straight line from points', () {
      final pts = List.generate(
        20,
        (i) => BoardPoint(x: i * 10.0, y: i * 5.0),
      );
      final res = ShapeRecognizer.recognize(pts);
      expect(res, isNotNull);
      expect(res!.shapeType, ShapeType.line);
    });

    test('Recognizes circle from closed circular points', () {
      final pts = List.generate(36, (i) {
        final a = (i / 35) * 2 * math.pi;
        return BoardPoint(
          x: 200 + 80 * math.cos(a),
          y: 200 + 80 * math.sin(a),
        );
      });
      final res = ShapeRecognizer.recognize(pts);
      expect(res, isNotNull);
      expect(res!.shapeType, ShapeType.circle);
    });
  });

  group('CoordinateSystem & UndoRedo Tests', () {
    test('Screen to world and back round-trip', () {
      final cs = CoordinateSystem();
      const pt = Offset(125, 340);
      final world = cs.screenToWorld(pt);
      final screen = cs.worldToScreen(world);
      expect((screen - pt).distance, lessThan(0.001));
    });

    test('UndoRedoManager pushes, undoes, and redoes', () {
      final mgr = UndoRedoManager<int>();
      mgr.pushState(1);
      mgr.pushState(2);
      expect(mgr.undo(3), 2);
      expect(mgr.redo(2), 3);
    });
  });

  group('BoardProject Serialization Tests', () {
    test('Serializes and deserializes BoardProject cleanly', () {
      final proj = BoardProject(
        id: 'p1',
        title: 'اختبار',
        pages: [
          const BoardPage(
            id: 'pg1',
            title: 'صفحة 1',
            elements: [
              TextElement(id: 't1', text: 'مرحباً', position: Offset(10, 20)),
            ],
          ),
        ],
        createdAtMs: 1000,
        updatedAtMs: 2000,
      );
      final decoded = BoardProject.fromJson(proj.toJson());
      expect(decoded.title, 'اختبار');
      expect(decoded.pages.first.elements.first, isA<TextElement>());
    });
  });
}
