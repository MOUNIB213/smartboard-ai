import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/engine/shape_recognizer.dart';
import '../../../core/engine/undo_redo_manager.dart';
import '../../../core/models/board_models.dart';
import '../../../core/storage/database_service.dart';

class WhiteboardState {
  final BoardProject project;
  final int currentPageIndex;
  final BoardTool activeTool;
  final PenType activePen;
  final ShapeType activeShape;
  final Color activeColor;
  final double strokeWidth;
  final double opacity;
  final List<Color> savedPalette;
  final Set<String> selectedIds;
  final List<BoardElement> clipboard;
  final bool palmRejectionEnabled;
  final bool isPresentationMode;
  final bool isFullscreen;
  final bool showRuler;
  final Offset rulerPosition;
  final double rulerAngle;
  final bool showProtractor;
  final Offset protractorPosition;
  final bool showCompass;
  final Offset compassCenter;
  final double compassRadius;
  final bool spotlightEnabled;
  final Offset spotlightCenter;
  final double spotlightRadius;
  final bool curtainEnabled;
  final double curtainFraction; // 0.0 to 1.0
  final List<Offset> laserTrail;
  final bool canUndo;
  final bool canRedo;
  final String searchQuery;

  const WhiteboardState({
    required this.project,
    this.currentPageIndex = 0,
    this.activeTool = BoardTool.pen,
    this.activePen = PenType.normal,
    this.activeShape = ShapeType.rectangle,
    this.activeColor = const Color(0xFF0F172A),
    this.strokeWidth = 3.5,
    this.opacity = 1.0,
    this.savedPalette = const [
      Color(0xFF0F172A),
      Color(0xFF2563EB),
      Color(0xFFDC2626),
      Color(0xFF16A34A),
      Color(0xFFD97706),
      Color(0xFF9333EA),
      Color(0xFFFFFFFF),
    ],
    this.selectedIds = const {},
    this.clipboard = const [],
    this.palmRejectionEnabled = true,
    this.isPresentationMode = false,
    this.isFullscreen = false,
    this.showRuler = false,
    this.rulerPosition = const Offset(200, 300),
    this.rulerAngle = 0.0,
    this.showProtractor = false,
    this.protractorPosition = const Offset(350, 350),
    this.showCompass = false,
    this.compassCenter = const Offset(400, 300),
    this.compassRadius = 110.0,
    this.spotlightEnabled = false,
    this.spotlightCenter = const Offset(400, 300),
    this.spotlightRadius = 140.0,
    this.curtainEnabled = false,
    this.curtainFraction = 0.5,
    this.laserTrail = const [],
    this.canUndo = false,
    this.canRedo = false,
    this.searchQuery = '',
  });

  BoardPage get currentPage =>
      project.pages[currentPageIndex.clamp(0, project.pages.length - 1)];

  WhiteboardState copyWith({
    BoardProject? project,
    int? currentPageIndex,
    BoardTool? activeTool,
    PenType? activePen,
    ShapeType? activeShape,
    Color? activeColor,
    double? strokeWidth,
    double? opacity,
    List<Color>? savedPalette,
    Set<String>? selectedIds,
    List<BoardElement>? clipboard,
    bool? palmRejectionEnabled,
    bool? isPresentationMode,
    bool? isFullscreen,
    bool? showRuler,
    Offset? rulerPosition,
    double? rulerAngle,
    bool? showProtractor,
    Offset? protractorPosition,
    bool? showCompass,
    Offset? compassCenter,
    double? compassRadius,
    bool? spotlightEnabled,
    Offset? spotlightCenter,
    double? spotlightRadius,
    bool? curtainEnabled,
    double? curtainFraction,
    List<Offset>? laserTrail,
    bool? canUndo,
    bool? canRedo,
    String? searchQuery,
  }) {
    return WhiteboardState(
      project: project ?? this.project,
      currentPageIndex: currentPageIndex ?? this.currentPageIndex,
      activeTool: activeTool ?? this.activeTool,
      activePen: activePen ?? this.activePen,
      activeShape: activeShape ?? this.activeShape,
      activeColor: activeColor ?? this.activeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      opacity: opacity ?? this.opacity,
      savedPalette: savedPalette ?? this.savedPalette,
      selectedIds: selectedIds ?? this.selectedIds,
      clipboard: clipboard ?? this.clipboard,
      palmRejectionEnabled: palmRejectionEnabled ?? this.palmRejectionEnabled,
      isPresentationMode: isPresentationMode ?? this.isPresentationMode,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      showRuler: showRuler ?? this.showRuler,
      rulerPosition: rulerPosition ?? this.rulerPosition,
      rulerAngle: rulerAngle ?? this.rulerAngle,
      showProtractor: showProtractor ?? this.showProtractor,
      protractorPosition: protractorPosition ?? this.protractorPosition,
      showCompass: showCompass ?? this.showCompass,
      compassCenter: compassCenter ?? this.compassCenter,
      compassRadius: compassRadius ?? this.compassRadius,
      spotlightEnabled: spotlightEnabled ?? this.spotlightEnabled,
      spotlightCenter: spotlightCenter ?? this.spotlightCenter,
      spotlightRadius: spotlightRadius ?? this.spotlightRadius,
      curtainEnabled: curtainEnabled ?? this.curtainEnabled,
      curtainFraction: curtainFraction ?? this.curtainFraction,
      laserTrail: laserTrail ?? this.laserTrail,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class WhiteboardController extends StateNotifier<WhiteboardState> {
  final _uuid = const Uuid();
  final UndoRedoManager<List<BoardPage>> _history = UndoRedoManager();
  Timer? _autoSaveTimer;
  Timer? _laserFadeTimer;

  WhiteboardController(BoardProject initialProject)
      : super(WhiteboardState(project: initialProject));

  void _commitPages(List<BoardPage> newPages, {bool recordUndo = true}) {
    if (recordUndo) {
      _history.pushState(state.project.pages);
    }
    final updated = state.project.copyWith(
      pages: newPages,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    state = state.copyWith(
      project: updated,
      canUndo: _history.canUndo,
      canRedo: _history.canRedo,
    );
    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 500), () {
      DatabaseService.instance.saveProject(state.project);
    });
  }

  Future<void> saveNow() async {
    await DatabaseService.instance.saveProject(state.project);
  }

  void setTool(BoardTool tool) =>
      state = state.copyWith(activeTool: tool, selectedIds: tool == BoardTool.select ? state.selectedIds : {});

  void setPen(PenType pen) =>
      state = state.copyWith(activeTool: BoardTool.pen, activePen: pen);

  void setShape(ShapeType shape) =>
      state = state.copyWith(activeTool: BoardTool.shape, activeShape: shape);

  void setColor(Color c) => state = state.copyWith(activeColor: c);
  void setStrokeWidth(double w) => state = state.copyWith(strokeWidth: w);
  void setOpacity(double o) => state = state.copyWith(opacity: o);

  void addColorToPalette(Color c) {
    if (!state.savedPalette.contains(c)) {
      state = state.copyWith(savedPalette: [...state.savedPalette, c]);
    }
  }

  void togglePalmRejection() => state =
      state.copyWith(palmRejectionEnabled: !state.palmRejectionEnabled);

  void togglePresentationMode() => state = state.copyWith(
        isPresentationMode: !state.isPresentationMode,
        isFullscreen: !state.isPresentationMode,
      );

  void toggleFullscreen() =>
      state = state.copyWith(isFullscreen: !state.isFullscreen);

  void toggleRuler() => state = state.copyWith(showRuler: !state.showRuler);
  void updateRuler(Offset pos, double angle) =>
      state = state.copyWith(rulerPosition: pos, rulerAngle: angle);

  void toggleProtractor() =>
      state = state.copyWith(showProtractor: !state.showProtractor);
  void updateProtractor(Offset pos) =>
      state = state.copyWith(protractorPosition: pos);

  void toggleCompass() => state = state.copyWith(showCompass: !state.showCompass);
  void updateCompass(Offset center, double radius) =>
      state = state.copyWith(compassCenter: center, compassRadius: radius);

  void toggleSpotlight() =>
      state = state.copyWith(spotlightEnabled: !state.spotlightEnabled);
  void updateSpotlight(Offset center, double radius) =>
      state = state.copyWith(spotlightCenter: center, spotlightRadius: radius);

  void toggleCurtain() =>
      state = state.copyWith(curtainEnabled: !state.curtainEnabled);
  void updateCurtain(double fraction) =>
      state = state.copyWith(curtainFraction: fraction.clamp(0.05, 0.95));

  void addLaserPoint(Offset point) {
    final trail = [...state.laserTrail, point];
    if (trail.length > 28) trail.removeAt(0);
    state = state.copyWith(laserTrail: trail);
    _laserFadeTimer?.cancel();
    _laserFadeTimer = Timer(const Duration(milliseconds: 650), () {
      state = state.copyWith(laserTrail: const []);
    });
  }

  void setBackground(BackgroundType bg) {
    final pages = [...state.project.pages];
    pages[state.currentPageIndex] =
        pages[state.currentPageIndex].copyWith(backgroundType: bg);
    _commitPages(pages);
  }

  void addPage() {
    final pages = [
      ...state.project.pages,
      BoardPage(
        id: _uuid.v4(),
        title: 'صفحة ${state.project.pages.length + 1}',
        backgroundType: state.currentPage.backgroundType,
      ),
    ];
    _commitPages(pages);
    state = state.copyWith(currentPageIndex: pages.length - 1, selectedIds: {});
  }

  void switchPage(int index) {
    if (index >= 0 && index < state.project.pages.length) {
      state = state.copyWith(currentPageIndex: index, selectedIds: {});
    }
  }

  void deletePage(int index) {
    if (state.project.pages.length <= 1) return;
    final pages = [...state.project.pages]..removeAt(index);
    _commitPages(pages);
    state = state.copyWith(
      currentPageIndex: index.clamp(0, pages.length - 1),
      selectedIds: {},
    );
  }

  void addStroke(List<BoardPoint> points) {
    if (points.isEmpty) return;

    // Smart pen shape recognition
    if (state.activePen == PenType.smart) {
      final recognized = ShapeRecognizer.recognize(points);
      if (recognized != null) {
        addElement(
          ShapeElement(
            id: _uuid.v4(),
            shapeType: recognized.shapeType,
            start: recognized.start,
            end: recognized.end,
            strokeColorValue: state.activeColor.value,
            strokeWidth: state.strokeWidth,
            opacity: state.opacity,
            zIndex: state.currentPage.elements.length,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
        return;
      }
    }

    final stroke = StrokeElement(
      id: _uuid.v4(),
      points: points,
      colorValue: state.activeColor.value,
      strokeWidth: state.strokeWidth,
      opacity: state.activePen == PenType.highlighter
          ? 0.35
          : state.opacity,
      penType: state.activePen,
      zIndex: state.currentPage.elements.length,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    addElement(stroke);
  }

  void addElement(BoardElement element) {
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    pages[state.currentPageIndex] = current.copyWith(
      elements: [...current.elements, element],
    );
    _commitPages(pages);
  }

  void updateElement(BoardElement updated) {
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements
        .map((e) => e.id == updated.id ? updated : e)
        .toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages);
  }

  void eraseAt(Offset worldPoint, double radius, {required bool fullStroke}) {
    final current = state.currentPage;
    bool changed = false;
    final List<BoardElement> nextElements = [];

    for (final el in current.elements) {
      if (el.isLocked) {
        nextElements.add(el);
        continue;
      }
      if (el is StrokeElement) {
        final hit = el.points.any(
          (p) => (p.offset + el.translation - worldPoint).distance <= radius + el.strokeWidth,
        );
        if (!hit) {
          nextElements.add(el);
        } else {
          changed = true;
          if (!fullStroke) {
            // Partial stroke splitting
            List<BoardPoint> segment = [];
            for (final p in el.points) {
              if ((p.offset + el.translation - worldPoint).distance > radius) {
                segment.add(p);
              } else {
                if (segment.length >= 2) {
                  nextElements.add(
                    StrokeElement(
                      id: _uuid.v4(),
                      points: segment,
                      colorValue: el.colorValue,
                      strokeWidth: el.strokeWidth,
                      opacity: el.opacity,
                      penType: el.penType,
                      zIndex: el.zIndex,
                      translation: el.translation,
                      createdAtMs: el.createdAtMs,
                    ),
                  );
                }
                segment = [];
              }
            }
            if (segment.length >= 2) {
              nextElements.add(
                StrokeElement(
                  id: _uuid.v4(),
                  points: segment,
                  colorValue: el.colorValue,
                  strokeWidth: el.strokeWidth,
                  opacity: el.opacity,
                  penType: el.penType,
                  zIndex: el.zIndex,
                  translation: el.translation,
                  createdAtMs: el.createdAtMs,
                ),
              );
            }
          }
        }
      } else {
        if (el.bounds.inflate(radius).contains(worldPoint)) {
          changed = true;
        } else {
          nextElements.add(el);
        }
      }
    }

    if (changed) {
      final pages = [...state.project.pages];
      pages[state.currentPageIndex] = current.copyWith(elements: nextElements);
      _commitPages(pages);
    }
  }

  void selectAt(Offset worldPoint, {bool multiSelect = false}) {
    final reversed = state.currentPage.elements.reversed;
    BoardElement? hit;
    for (final el in reversed) {
      if (el.bounds.inflate(10).contains(worldPoint)) {
        hit = el;
        break;
      }
    }
    if (hit == null) {
      if (!multiSelect) state = state.copyWith(selectedIds: {});
      return;
    }

    // If element belongs to a group, select whole group
    final Set<String> groupIds = hit.groupId != null
        ? state.currentPage.elements
            .where((e) => e.groupId == hit!.groupId)
            .map((e) => e.id)
            .toSet()
        : {hit.id};

    if (multiSelect) {
      final next = {...state.selectedIds};
      if (next.containsAll(groupIds)) {
        next.removeAll(groupIds);
      } else {
        next.addAll(groupIds);
      }
      state = state.copyWith(selectedIds: next);
    } else {
      state = state.copyWith(selectedIds: groupIds);
    }
  }

  void moveSelected(Offset delta) {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements.map((e) {
      if (state.selectedIds.contains(e.id) && !e.isLocked) {
        return e.copyWithBase(translation: e.translation + delta);
      }
      return e;
    }).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages, recordUndo: false);
  }

  void toggleLockSelected() {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements.map((e) {
      if (state.selectedIds.contains(e.id)) {
        return e.copyWithBase(isLocked: !e.isLocked);
      }
      return e;
    }).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages);
  }

  void groupSelected() {
    if (state.selectedIds.length < 2) return;
    final gid = _uuid.v4();
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements.map((e) {
      if (state.selectedIds.contains(e.id)) {
        return e.copyWithBase(groupId: gid);
      }
      return e;
    }).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages);
  }

  void ungroupSelected() {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements.map((e) {
      if (state.selectedIds.contains(e.id)) {
        return e.copyWithBase(clearGroupId: true);
      }
      return e;
    }).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages);
  }

  void copySelected() {
    final copied = state.currentPage.elements
        .where((e) => state.selectedIds.contains(e.id))
        .toList();
    state = state.copyWith(clipboard: copied);
  }

  void pasteClipboard() {
    if (state.clipboard.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final pasted = state.clipboard.map((e) {
      final json = e.toJson();
      json['id'] = _uuid.v4();
      json['tx'] = ((json['tx'] as num?)?.toDouble() ?? 0.0) + 28.0;
      json['ty'] = ((json['ty'] as num?)?.toDouble() ?? 0.0) + 28.0;
      return BoardElement.fromJson(json);
    }).toList();
    pages[state.currentPageIndex] = current.copyWith(
      elements: [...current.elements, ...pasted],
    );
    _commitPages(pages);
    state = state.copyWith(selectedIds: pasted.map((e) => e.id).toSet());
  }

  void deleteSelected() {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final nextEls = current.elements
        .where((e) => !state.selectedIds.contains(e.id) || e.isLocked)
        .toList();
    pages[state.currentPageIndex] = current.copyWith(elements: nextEls);
    _commitPages(pages);
    state = state.copyWith(selectedIds: {});
  }

  void bringSelectedToFront() {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final others = current.elements.where((e) => !state.selectedIds.contains(e.id)).toList();
    final sel = current.elements.where((e) => state.selectedIds.contains(e.id)).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: [...others, ...sel]);
    _commitPages(pages);
  }

  void sendSelectedToBack() {
    if (state.selectedIds.isEmpty) return;
    final pages = [...state.project.pages];
    final current = pages[state.currentPageIndex];
    final sel = current.elements.where((e) => state.selectedIds.contains(e.id)).toList();
    final others = current.elements.where((e) => !state.selectedIds.contains(e.id)).toList();
    pages[state.currentPageIndex] = current.copyWith(elements: [...sel, ...others]);
    _commitPages(pages);
  }

  void createSnapshot(String label) {
    final snap = BoardSnapshot(
      id: _uuid.v4(),
      label: label,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      pages: state.project.pages,
    );
    final updated = state.project.copyWith(
      snapshots: [snap, ...state.project.snapshots],
    );
    state = state.copyWith(project: updated);
    _scheduleAutoSave();
  }

  void restoreSnapshot(BoardSnapshot snapshot) {
    _commitPages(snapshot.pages);
    state = state.copyWith(currentPageIndex: 0, selectedIds: {});
  }

  void undo() {
    final prev = _history.undo(state.project.pages);
    if (prev != null) {
      _commitPages(prev, recordUndo: false);
    }
  }

  void redo() {
    final next = _history.redo(state.project.pages);
    if (next != null) {
      _commitPages(next, recordUndo: false);
    }
  }

  void setSearchQuery(String q) => state = state.copyWith(searchQuery: q);

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _laserFadeTimer?.cancel();
    super.dispose();
  }
}

final whiteboardProvider = StateNotifierProvider.family<WhiteboardController,
    WhiteboardState, BoardProject>(
  (ref, project) => WhiteboardController(project),
);
