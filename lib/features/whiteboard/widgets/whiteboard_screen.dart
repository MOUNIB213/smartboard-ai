import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/engine/coordinate_system.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/board_models.dart';
import '../../../core/storage/database_service.dart';
import '../../collaboration/collaboration_service.dart';
import '../../edu_tools/edu_tools_widgets.dart';
import '../../import_export/export_service.dart';
import '../../import_export/file_import_service.dart';
import '../../media/media_recording_service.dart';
import '../painters/board_painters.dart';
import '../state/whiteboard_controller.dart';
import 'ai_assistant_sheet.dart';

class WhiteboardScreen extends ConsumerStatefulWidget {
  final BoardProject project;
  const WhiteboardScreen({super.key, required this.project});

  @override
  ConsumerState<WhiteboardScreen> createState() => _WhiteboardScreenState();
}

class _WhiteboardScreenState extends ConsumerState<WhiteboardScreen> {
  final TransformationController _transformCtrl = TransformationController();
  final GlobalKey _canvasRepaintKey = GlobalKey();
  final _uuid = const Uuid();
  final Map<String, ui.Image> _loadedImages = {};
  final MediaRecordingService _mediaService = MediaRecordingService();
  final CollaborationService _collabService = CollaborationService();

  List<BoardPoint> _activeStroke = [];
  Offset? _shapeStart;
  ShapeElement? _previewShape;
  Offset? _lastPanWorld;
  bool _showTimerWidget = false;
  bool _isRecordingAudio = false;
  bool _isRecordingScreen = false;

  @override
  void initState() {
    super.initState();
    _preloadPageImages();
  }

  Future<void> _preloadPageImages() async {
    final state = ref.read(whiteboardProvider(widget.project));
    for (final el in state.currentPage.elements) {
      if (el is ImageElement && !_loadedImages.containsKey(el.imagePath)) {
        final file = File(el.imagePath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          if (mounted) {
            setState(() => _loadedImages[el.imagePath] = frame.image);
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    _mediaService.dispose();
    _collabService.dispose();
    super.dispose();
  }

  CoordinateSystem get _coords => CoordinateSystem(_transformCtrl.value);

  bool _shouldRejectPalm(PointerEvent event, WhiteboardState state) {
    if (!state.palmRejectionEnabled) return false;
    if (event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus ||
        event.kind == PointerDeviceKind.mouse) {
      return false;
    }
    // Reject broad palm contact area on touch screens
    return event.radiusMajor > 28.0;
  }

  void _onPointerDown(PointerDownEvent event, WhiteboardState state,
      WhiteboardController ctrl) {
    if (_shouldRejectPalm(event, state)) return;
    var worldPt = _coords.screenToWorld(event.localPosition);

    if (state.showRuler && state.activeTool == BoardTool.pen) {
      worldPt = CoordinateSystem.snapToRuler(
        point: worldPt,
        rulerOrigin: state.rulerPosition,
        rulerAngleRad: state.rulerAngle,
      );
    }

    switch (state.activeTool) {
      case BoardTool.pen:
        setState(() {
          _activeStroke = [
            BoardPoint(
              x: worldPt.dx,
              y: worldPt.dy,
              pressure: event.pressure.clamp(0.1, 1.0),
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            )
          ];
        });
        break;
      case BoardTool.shape:
        setState(() {
          _shapeStart = worldPt;
          _previewShape = ShapeElement(
            id: 'preview',
            shapeType: state.activeShape,
            start: worldPt,
            end: worldPt,
            strokeColorValue: state.activeColor.value,
            strokeWidth: state.strokeWidth,
            opacity: state.opacity,
          );
        });
        break;
      case BoardTool.eraserPartial:
        ctrl.eraseAt(worldPt, 16.0, fullStroke: false);
        break;
      case BoardTool.eraserFull:
        ctrl.eraseAt(worldPt, 18.0, fullStroke: true);
        break;
      case BoardTool.select:
        ctrl.selectAt(worldPt);
        _lastPanWorld = worldPt;
        break;
      case BoardTool.text:
        _openTextOrEquationDialog(ctrl, worldPt);
        break;
      case BoardTool.laser:
        ctrl.addLaserPoint(event.localPosition);
        break;
      case BoardTool.spotlight:
        ctrl.updateSpotlight(event.localPosition, state.spotlightRadius);
        break;
      case BoardTool.curtain:
        final h = MediaQuery.of(context).size.height;
        ctrl.updateCurtain(event.localPosition.dy / h);
        break;
      default:
        break;
    }
  }

  void _onPointerMove(PointerMoveEvent event, WhiteboardState state,
      WhiteboardController ctrl) {
    if (_shouldRejectPalm(event, state)) return;
    var worldPt = _coords.screenToWorld(event.localPosition);

    if (state.showRuler && state.activeTool == BoardTool.pen) {
      worldPt = CoordinateSystem.snapToRuler(
        point: worldPt,
        rulerOrigin: state.rulerPosition,
        rulerAngleRad: state.rulerAngle,
      );
    }

    switch (state.activeTool) {
      case BoardTool.pen:
        setState(() {
          _activeStroke = [
            ..._activeStroke,
            BoardPoint(
              x: worldPt.dx,
              y: worldPt.dy,
              pressure: event.pressure.clamp(0.1, 1.0),
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            )
          ];
        });
        break;
      case BoardTool.shape:
        if (_shapeStart != null) {
          setState(() {
            _previewShape = ShapeElement(
              id: 'preview',
              shapeType: state.activeShape,
              start: _shapeStart!,
              end: worldPt,
              strokeColorValue: state.activeColor.value,
              strokeWidth: state.strokeWidth,
              opacity: state.opacity,
            );
          });
        }
        break;
      case BoardTool.eraserPartial:
        ctrl.eraseAt(worldPt, 16.0, fullStroke: false);
        break;
      case BoardTool.eraserFull:
        ctrl.eraseAt(worldPt, 18.0, fullStroke: true);
        break;
      case BoardTool.select:
        if (_lastPanWorld != null && state.selectedIds.isNotEmpty) {
          ctrl.moveSelected(worldPt - _lastPanWorld!);
          _lastPanWorld = worldPt;
        }
        break;
      case BoardTool.laser:
        ctrl.addLaserPoint(event.localPosition);
        break;
      case BoardTool.spotlight:
        ctrl.updateSpotlight(event.localPosition, state.spotlightRadius);
        break;
      case BoardTool.curtain:
        final h = MediaQuery.of(context).size.height;
        ctrl.updateCurtain(event.localPosition.dy / h);
        break;
      default:
        break;
    }
  }

  void _onPointerUp(PointerUpEvent event, WhiteboardState state,
      WhiteboardController ctrl) {
    if (state.activeTool == BoardTool.pen && _activeStroke.isNotEmpty) {
      ctrl.addStroke(_activeStroke);
      setState(() => _activeStroke = []);
    } else if (state.activeTool == BoardTool.shape && _previewShape != null) {
      ctrl.addElement(
        ShapeElement(
          id: _uuid.v4(),
          shapeType: _previewShape!.shapeType,
          start: _previewShape!.start,
          end: _previewShape!.end,
          strokeColorValue: state.activeColor.value,
          strokeWidth: state.strokeWidth,
          opacity: state.opacity,
          zIndex: state.currentPage.elements.length,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      setState(() {
        _shapeStart = null;
        _previewShape = null;
      });
    }
    _lastPanWorld = null;
  }

  Future<Uint8List?> _captureSnapshotBytes() async {
    try {
      final boundary = _canvasRepaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final img = await boundary.toImage(pixelRatio: 1.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  void _openTextOrEquationDialog(WhiteboardController ctrl, Offset worldPos,
      {bool isMath = false}) {
    final textCtrl = TextEditingController();
    bool bold = false;
    bool italic = false;
    bool underline = false;
    bool rtl = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(isMath ? 'إدراج معادلة رياضية' : 'إدراج نص'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.format_bold,
                        color: bold ? Colors.blue : null),
                    onPressed: () => setS(() => bold = !bold),
                  ),
                  IconButton(
                    icon: Icon(Icons.format_italic,
                        color: italic ? Colors.blue : null),
                    onPressed: () => setS(() => italic = !italic),
                  ),
                  IconButton(
                    icon: Icon(Icons.format_underline,
                        color: underline ? Colors.blue : null),
                    onPressed: () => setS(() => underline = !underline),
                  ),
                  IconButton(
                    icon: Icon(rtl
                        ? Icons.format_textdirection_r_to_l
                        : Icons.format_textdirection_l_to_r),
                    onPressed: () => setS(() => rtl = !rtl),
                  ),
                ],
              ),
              if (isMath)
                Wrap(
                  spacing: 4,
                  children: ['∑', '∫', '√', 'π', '∞', '≠', '≤', '≥', '±', '÷', '×', 'x²']
                      .map((sym) => ActionChip(
                            label: Text(sym),
                            onPressed: () {
                              textCtrl.text += sym;
                            },
                          ))
                      .toList(),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: textCtrl,
                maxLines: 3,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: isMath ? 'مثال: x² + 2x + 1 = 0' : 'اكتب النص هنا...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (textCtrl.text.trim().isNotEmpty) {
                  ctrl.addElement(
                    TextElement(
                      id: _uuid.v4(),
                      text: textCtrl.text.trim(),
                      position: worldPos,
                      fontSize: 22,
                      colorValue: ref
                          .read(whiteboardProvider(widget.project))
                          .activeColor
                          .value,
                      isBold: bold,
                      isItalic: italic,
                      isUnderline: underline,
                      isRtl: rtl,
                      isMathEquation: isMath,
                      createdAtMs: DateTime.now().millisecondsSinceEpoch,
                    ),
                  );
                }
                Navigator.pop(ctx);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  void _openFunctionPlotDialog(WhiteboardController ctrl) {
    final exprCtrl = TextEditingController(text: 'x^2 - 4');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رسم دالة بيانية f(x)'),
        content: TextField(
          controller: exprCtrl,
          decoration: const InputDecoration(
            labelText: 'الدالة (مثال: sin(x)*5 أو x^2 - 4)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              ctrl.addElement(
                FunctionPlotElement(
                  id: _uuid.v4(),
                  expression: exprCtrl.text.trim(),
                  position: const Offset(150, 150),
                  createdAtMs: DateTime.now().millisecondsSinceEpoch,
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('رسم'),
          ),
        ],
      ),
    );
  }

  void _openTableDialog(WhiteboardController ctrl) {
    ctrl.addElement(
      TableElement(
        id: _uuid.v4(),
        position: const Offset(140, 160),
        rows: 4,
        cols: 3,
        cells: const [
          ['العنصر', 'القيمة', 'الملاحظة'],
          ['1', '100', 'مكتمل'],
          ['2', '250', 'قيد العمل'],
          ['3', '300', 'ممتاز'],
        ],
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  void _openMindMapDialog(WhiteboardController ctrl) {
    final rootId = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.addElement(MindMapNodeElement(
      id: rootId,
      text: 'الفكرة الرئيسية',
      position: const Offset(320, 220),
      colorValue: 0xFF2563EB,
      createdAtMs: now,
    ));
    ctrl.addElement(MindMapNodeElement(
      id: _uuid.v4(),
      text: 'فرع 1',
      position: const Offset(110, 130),
      colorValue: 0xFF16A34A,
      parentId: rootId,
      createdAtMs: now,
    ));
    ctrl.addElement(MindMapNodeElement(
      id: _uuid.v4(),
      text: 'فرع 2',
      position: const Offset(530, 130),
      colorValue: 0xFFD97706,
      parentId: rootId,
      createdAtMs: now,
    ));
  }

  void _openImportMenu(WhiteboardController ctrl) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('استيراد صور من المعرض (متعددة)'),
              onTap: () async {
                Navigator.pop(ctx);
                final imgs = await FileImportService.pickImagesFromGallery(multiple: true);
                for (final img in imgs) {
                  ctrl.addElement(img);
                }
                await _preloadPageImages();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('التقاط صورة بالكاميرا'),
              onTap: () async {
                Navigator.pop(ctx);
                final img = await FileImportService.captureImageFromCamera();
                if (img != null) {
                  ctrl.addElement(img);
                  await _preloadPageImages();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('استيراد PDF / Word / PowerPoint / Excel / SVG / TXT'),
              onTap: () async {
                Navigator.pop(ctx);
                final items = await FileImportService.pickAndImportDocument();
                for (final item in items) {
                  ctrl.addElement(item);
                }
                await _preloadPageImages();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openExportMenu(WhiteboardState state) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('تصدير PDF'),
              onTap: () async {
                Navigator.pop(ctx);
                final png = await _captureSnapshotBytes();
                final pdf = await ExportService.exportProjectToPdf(
                  state.project,
                  currentCanvasPng: png,
                );
                await ExportService.shareFile(pdf, subject: state.project.title);
              },
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('تصدير صورة PNG عالية الدقة'),
              onTap: () async {
                Navigator.pop(ctx);
                final file = await ExportService.captureCanvasImage(
                  _canvasRepaintKey,
                  fileName: state.project.title,
                );
                if (file != null) {
                  await ExportService.shareFile(file);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.polyline),
              title: const Text('تصدير SVG متجهي'),
              onTap: () async {
                Navigator.pop(ctx);
                final svg = await ExportService.exportPageToSvg(state.currentPage);
                await ExportService.shareFile(svg);
              },
            ),
            ListTile(
              leading: const Icon(Icons.slideshow),
              title: const Text('تصدير PowerPoint (PPTX)'),
              onTap: () async {
                Navigator.pop(ctx);
                final pptx = await ExportService.exportProjectToPptx(state.project);
                await ExportService.shareFile(pptx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive),
              title: const Text('نسخة احتياطية قابلة للتعديل (.sbai)'),
              onTap: () async {
                Navigator.pop(ctx);
                final sbai = await DatabaseService.instance.exportProjectBackup(state.project);
                await ExportService.shareFile(sbai);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(whiteboardProvider(widget.project));
    final ctrl = ref.read(whiteboardProvider(widget.project).notifier);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): ctrl.undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): ctrl.redo,
        const SingleActivator(LogicalKeyboardKey.keyC, control: true): ctrl.copySelected,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true): ctrl.pasteClipboard,
        const SingleActivator(LogicalKeyboardKey.delete): ctrl.deleteSelected,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): ctrl.saveNow,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: state.isFullscreen
              ? null
              : AppBar(
                  title: Text(state.project.title, overflow: TextOverflow.ellipsis),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.undo),
                      onPressed: state.canUndo ? ctrl.undo : null,
                      tooltip: l10n.t('undo'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.redo),
                      onPressed: state.canRedo ? ctrl.redo : null,
                      tooltip: l10n.t('redo'),
                    ),
                    IconButton(
                      icon: Icon(_isRecordingAudio ? Icons.stop_circle : Icons.mic,
                          color: _isRecordingAudio ? Colors.red : null),
                      tooltip: l10n.t('record'),
                      onPressed: () async {
                        if (_isRecordingAudio) {
                          final path = await _mediaService.stopAudioRecording();
                          setState(() => _isRecordingAudio = false);
                          if (path != null && mounted) {
                            ctrl.addElement(MediaElement(
                              id: _uuid.v4(),
                              mediaType: 'audio',
                              pathOrUrl: path,
                              title: 'تسجيل صوتي',
                              position: const Offset(120, 120),
                            ));
                          }
                        } else {
                          final ok = await _mediaService
                              .startAudioRecording(state.currentPage.id);
                          if (ok) setState(() => _isRecordingAudio = true);
                        }
                      },
                    ),
                    IconButton(
                      icon: Icon(_isRecordingScreen ? Icons.videocam_off : Icons.screen_share,
                          color: _isRecordingScreen ? Colors.red : null),
                      tooltip: 'تسجيل الشاشة',
                      onPressed: () async {
                        if (_isRecordingScreen) {
                          final p = await _mediaService.stopScreenRecording();
                          setState(() => _isRecordingScreen = false);
                          if (p != null && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تم حفظ تسجيل الشاشة: $p')),
                            );
                          }
                        } else {
                          final ok = await _mediaService.startScreenRecording();
                          setState(() => _isRecordingScreen = ok);
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.auto_awesome, color: Color(0xFF2563EB)),
                      tooltip: l10n.t('ai_assistant'),
                      onPressed: () {
                        final textCtx = state.currentPage.elements
                            .whereType<TextElement>()
                            .map((e) => e.text)
                            .join('\n');
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => AiAssistantSheet(
                            boardTextContext: textCtx,
                            captureSnapshot: _captureSnapshotBytes,
                            onInsertToBoard: ctrl.addElement,
                          ),
                        );
                      },
                    ),
                    PopupMenuButton<String>(
                      onSelected: (val) async {
                        if (val == 'import') _openImportMenu(ctrl);
                        if (val == 'export') _openExportMenu(state);
                        if (val == 'present') ctrl.togglePresentationMode();
                        if (val == 'snapshot') {
                          ctrl.createSnapshot('إصدار ${state.project.snapshots.length + 1}');
                        }
                        if (val == 'share') {
                          final link = _collabService.generateShareLink(
                              state.project.id, ShareRole.editor);
                          await Clipboard.setData(ClipboardData(text: link));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ رابط المشاركة والتعاون')),
                            );
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'import', child: Text('استيراد ملفات وصور')),
                        const PopupMenuItem(value: 'export', child: Text('تصدير ومشاركة')),
                        const PopupMenuItem(value: 'present', child: Text('وضع العرض التقديمي')),
                        const PopupMenuItem(value: 'snapshot', child: Text('حفظ نقطة في السجل الزمني')),
                        const PopupMenuItem(value: 'share', child: Text('نسخ رابط التعاون المباشر')),
                      ],
                    ),
                  ],
                ),
          body: Stack(
            children: [
              // Infinite Canvas
              Positioned.fill(
                child: Listener(
                  onPointerDown: (e) => _onPointerDown(e, state, ctrl),
                  onPointerMove: (e) => _onPointerMove(e, state, ctrl),
                  onPointerUp: (e) => _onPointerUp(e, state, ctrl),
                  child: InteractiveViewer(
                    transformationController: _transformCtrl,
                    panEnabled: state.activeTool == BoardTool.pan,
                    scaleEnabled: true,
                    boundaryMargin: const EdgeInsets.all(double.infinity),
                    minScale: 0.15,
                    maxScale: 6.0,
                    child: RepaintBoundary(
                      key: _canvasRepaintKey,
                      child: SizedBox(
                        width: 4000,
                        height: 4000,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: BackgroundPainter(
                                  type: state.currentPage.backgroundType,
                                  transform: _transformCtrl.value,
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: ElementsPainter(
                                    elements: state.currentPage.elements,
                                    selectedIds: state.selectedIds,
                                    loadedImages: _loadedImages,
                                    searchQuery: state.searchQuery,
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: CustomPaint(
                                painter: ActiveStrokePainter(
                                  activePoints: _activeStroke,
                                  previewShape: _previewShape,
                                  color: state.activeColor,
                                  strokeWidth: state.strokeWidth,
                                  opacity: state.opacity,
                                  penType: state.activePen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Screen-space Overlays (Laser, Ruler, Protractor, Compass, Spotlight, Curtain)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: OverlayToolsPainter(
                      laserTrail: state.laserTrail,
                      showRuler: state.showRuler,
                      rulerPos: state.rulerPosition,
                      rulerAngle: state.rulerAngle,
                      showProtractor: state.showProtractor,
                      protractorPos: state.protractorPosition,
                      showCompass: state.showCompass,
                      compassCenter: state.compassCenter,
                      compassRadius: state.compassRadius,
                      spotlightEnabled: state.spotlightEnabled,
                      spotlightCenter: state.spotlightCenter,
                      spotlightRadius: state.spotlightRadius,
                      curtainEnabled: state.curtainEnabled,
                      curtainFraction: state.curtainFraction,
                    ),
                  ),
                ),
              ),

              // Page indicator top-left
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: state.currentPageIndex > 0
                              ? () => ctrl.switchPage(state.currentPageIndex - 1)
                              : null,
                        ),
                        Text(
                          '${state.currentPageIndex + 1} / ${state.project.pages.length}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: state.currentPageIndex < state.project.pages.length - 1
                              ? () => ctrl.switchPage(state.currentPageIndex + 1)
                              : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_box_outlined),
                          onPressed: ctrl.addPage,
                          tooltip: l10n.t('add_page'),
                        ),
                        if (state.isFullscreen)
                          IconButton(
                            icon: const Icon(Icons.fullscreen_exit),
                            onPressed: ctrl.toggleFullscreen,
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Selected Elements Quick Actions
              if (state.selectedIds.isNotEmpty)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.copy), onPressed: ctrl.copySelected),
                        IconButton(icon: const Icon(Icons.paste), onPressed: ctrl.pasteClipboard),
                        IconButton(icon: const Icon(Icons.lock_outline), onPressed: ctrl.toggleLockSelected),
                        IconButton(icon: const Icon(Icons.group_work), onPressed: ctrl.groupSelected),
                        IconButton(icon: const Icon(Icons.flip_to_front), onPressed: ctrl.bringSelectedToFront),
                        IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: ctrl.deleteSelected),
                      ],
                    ),
                  ),
                ),

              // Floating Timer / Clock / Counter
              if (_showTimerWidget)
                Positioned(
                  top: 72,
                  left: 16,
                  child: FloatingTimerWidget(
                    onClose: () => setState(() => _showTimerWidget = false),
                  ),
                ),

              // Main Bottom Floating Toolbar
              Positioned(
                bottom: 16,
                left: 16,
                right: 16,
                child: Center(
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(20),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _toolBtn(Icons.near_me, BoardTool.select, state, ctrl, 'تحديد'),
                          _toolBtn(Icons.pan_tool_alt, BoardTool.pan, state, ctrl, 'تحريك'),
                          _penMenu(state, ctrl),
                          _eraserMenu(state, ctrl),
                          _shapesMenu(state, ctrl),
                          IconButton(
                            icon: const Icon(Icons.text_fields),
                            tooltip: 'نص',
                            onPressed: () => ctrl.setTool(BoardTool.text),
                          ),
                          _colorMenu(state, ctrl),
                          _eduToolsMenu(ctrl, state),
                          _presentationMenu(state, ctrl),
                          _backgroundMenu(state, ctrl),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolBtn(IconData icon, BoardTool tool, WhiteboardState state,
      WhiteboardController ctrl, String tip) {
    final active = state.activeTool == tool;
    return IconButton(
      icon: Icon(icon, color: active ? const Color(0xFF2563EB) : null),
      tooltip: tip,
      onPressed: () => ctrl.setTool(tool),
    );
  }

  Widget _penMenu(WhiteboardState state, WhiteboardController ctrl) {
    return PopupMenuButton<PenType>(
      icon: Icon(Icons.edit,
          color: state.activeTool == BoardTool.pen ? const Color(0xFF2563EB) : null),
      tooltip: 'الأقلام',
      onSelected: ctrl.setPen,
      itemBuilder: (_) => const [
        PopupMenuItem(value: PenType.normal, child: Text('قلم عادي')),
        PopupMenuItem(value: PenType.ink, child: Text('قلم حبر (حساس للضغط)')),
        PopupMenuItem(value: PenType.pencil, child: Text('قلم رصاص')),
        PopupMenuItem(value: PenType.arabicCalligraphy, child: Text('قلم خط عربي')),
        PopupMenuItem(value: PenType.highlighter, child: Text('قلم تحديد Highlighter')),
        PopupMenuItem(value: PenType.neon, child: Text('قلم نيون مضيء')),
        PopupMenuItem(value: PenType.smart, child: Text('قلم ذكي (تحسين الأشكال)')),
      ],
    );
  }

  Widget _eraserMenu(WhiteboardState state, WhiteboardController ctrl) {
    return PopupMenuButton<BoardTool>(
      icon: Icon(Icons.cleaning_services,
          color: (state.activeTool == BoardTool.eraserPartial ||
                  state.activeTool == BoardTool.eraserFull)
              ? const Color(0xFF2563EB)
              : null),
      tooltip: 'الممحاة',
      onSelected: ctrl.setTool,
      itemBuilder: (_) => const [
        PopupMenuItem(value: BoardTool.eraserPartial, child: Text('ممحاة جزئية')),
        PopupMenuItem(value: BoardTool.eraserFull, child: Text('ممحاة كاملة للخط')),
      ],
    );
  }

  Widget _shapesMenu(WhiteboardState state, WhiteboardController ctrl) {
    return PopupMenuButton<ShapeType>(
      icon: Icon(Icons.category,
          color: state.activeTool == BoardTool.shape ? const Color(0xFF2563EB) : null),
      tooltip: 'الأشكال والهندسة والفيزياء',
      onSelected: ctrl.setShape,
      itemBuilder: (_) => const [
        PopupMenuItem(value: ShapeType.line, child: Text('خط مستقيم')),
        PopupMenuItem(value: ShapeType.arrowSingle, child: Text('سهم')),
        PopupMenuItem(value: ShapeType.arrowDouble, child: Text('سهم مزدوج')),
        PopupMenuItem(value: ShapeType.rectangle, child: Text('مستطيل')),
        PopupMenuItem(value: ShapeType.circle, child: Text('دائرة')),
        PopupMenuItem(value: ShapeType.triangle, child: Text('مثلث')),
        PopupMenuItem(value: ShapeType.polygon, child: Text('مضلع سداسي')),
        PopupMenuItem(value: ShapeType.coordinateAxes, child: Text('محاور إحداثية')),
        PopupMenuItem(value: ShapeType.flowchartProcess, child: Text('مخطط انسيابي: عملية')),
        PopupMenuItem(value: ShapeType.flowchartDecision, child: Text('مخطط انسيابي: قرار')),
        PopupMenuItem(value: ShapeType.physicsResistor, child: Text('فيزياء: مقاومة')),
        PopupMenuItem(value: ShapeType.physicsBattery, child: Text('فيزياء: بطارية')),
        PopupMenuItem(value: ShapeType.physicsLamp, child: Text('فيزياء: مصباح')),
      ],
    );
  }

  Widget _colorMenu(WhiteboardState state, WhiteboardController ctrl) {
    return IconButton(
      icon: CircleAvatar(radius: 11, backgroundColor: state.activeColor),
      tooltip: 'اللون والسماكة',
      onPressed: () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تخصيص القلم واللون'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: state.savedPalette
                      .map((c) => GestureDetector(
                            onTap: () {
                              ctrl.setColor(c);
                              Navigator.pop(ctx);
                            },
                            child: CircleAvatar(backgroundColor: c, radius: 18),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 16),
                Text('السماكة: ${state.strokeWidth.toStringAsFixed(1)}'),
                Slider(
                  min: 1,
                  max: 24,
                  value: state.strokeWidth,
                  onChanged: ctrl.setStrokeWidth,
                ),
                Text('الشفافية: ${(state.opacity * 100).round()}%'),
                Slider(
                  min: 0.1,
                  max: 1.0,
                  value: state.opacity,
                  onChanged: ctrl.setOpacity,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _eduToolsMenu(WhiteboardController ctrl, WhiteboardState state) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.calculate),
      tooltip: 'الأدوات التعليمية والهندسية',
      onSelected: (v) {
        if (v == 'ruler') ctrl.toggleRuler();
        if (v == 'protractor') ctrl.toggleProtractor();
        if (v == 'compass') ctrl.toggleCompass();
        if (v == 'math') _openTextOrEquationDialog(ctrl, const Offset(180, 180), isMath: true);
        if (v == 'plot') _openFunctionPlotDialog(ctrl);
        if (v == 'table') _openTableDialog(ctrl);
        if (v == 'mindmap') _openMindMapDialog(ctrl);
        if (v == 'wheel') {
          showDialog(context: context, builder: (_) => const RandomWheelDialog());
        }
        if (v == 'flashcard') {
          ctrl.addElement(FlashcardElement(
            id: _uuid.v4(),
            question: 'ما هو قانون فيثاغورس؟',
            answer: 'a² + b² = c²',
            position: const Offset(200, 200),
          ));
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'ruler', child: Text('مسطرة رقمية')),
        PopupMenuItem(value: 'protractor', child: Text('منقلة رقمية')),
        PopupMenuItem(value: 'compass', child: Text('فرجار رقمي')),
        PopupMenuItem(value: 'math', child: Text('محرر معادلات رياضية')),
        PopupMenuItem(value: 'plot', child: Text('رسم دالة بيانية')),
        PopupMenuItem(value: 'table', child: Text('إدراج جدول')),
        PopupMenuItem(value: 'mindmap', child: Text('خريطة ذهنية')),
        PopupMenuItem(value: 'flashcard', child: Text('بطاقة تعليمية')),
        PopupMenuItem(value: 'wheel', child: Text('عجلة اختيار عشوائي')),
      ],
    );
  }

  Widget _presentationMenu(WhiteboardState state, WhiteboardController ctrl) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.present_to_all),
      tooltip: 'أدوات العرض',
      onSelected: (v) {
        if (v == 'laser') ctrl.setTool(BoardTool.laser);
        if (v == 'spotlight') {
          ctrl.toggleSpotlight();
          if (!state.spotlightEnabled) ctrl.setTool(BoardTool.spotlight);
        }
        if (v == 'curtain') {
          ctrl.toggleCurtain();
          if (!state.curtainEnabled) ctrl.setTool(BoardTool.curtain);
        }
        if (v == 'timer') setState(() => _showTimerWidget = !_showTimerWidget);
        if (v == 'fullscreen') ctrl.toggleFullscreen();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'laser', child: Text('مؤشر ليزر')),
        PopupMenuItem(value: 'spotlight', child: Text('تسليط الضوء Spotlight')),
        PopupMenuItem(value: 'curtain', child: Text('ستارة رقمية')),
        PopupMenuItem(value: 'timer', child: Text('مؤقت وساعة وعداد')),
        PopupMenuItem(value: 'fullscreen', child: Text('ملء الشاشة')),
      ],
    );
  }

  Widget _backgroundMenu(WhiteboardState state, WhiteboardController ctrl) {
    return PopupMenuButton<BackgroundType>(
      icon: const Icon(Icons.grid_on),
      tooltip: 'الخلفية',
      onSelected: ctrl.setBackground,
      itemBuilder: (_) => const [
        PopupMenuItem(value: BackgroundType.white, child: Text('بيضاء')),
        PopupMenuItem(value: BackgroundType.black, child: Text('سوداء')),
        PopupMenuItem(value: BackgroundType.grid, child: Text('مربعات')),
        PopupMenuItem(value: BackgroundType.lined, child: Text('أسطر')),
        PopupMenuItem(value: BackgroundType.dotted, child: Text('نقاط')),
        PopupMenuItem(value: BackgroundType.engineering, child: Text('ورق هندسي')),
      ],
    );
  }
}
