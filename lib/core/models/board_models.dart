import 'dart:ui';

enum PenType {
  normal,
  ink,
  pencil,
  arabicCalligraphy,
  highlighter,
  neon,
  smart,
}

enum ShapeType {
  line,
  arrowSingle,
  arrowDouble,
  rectangle,
  square,
  circle,
  ellipse,
  triangle,
  polygon,
  arc,
  flowchartProcess,
  flowchartDecision,
  flowchartStartEnd,
  physicsResistor,
  physicsBattery,
  physicsCapacitor,
  physicsSwitch,
  physicsLamp,
  coordinateAxes,
}

enum BackgroundType {
  white,
  black,
  grid,
  lined,
  dotted,
  engineering,
}

enum BoardTool {
  select,
  pan,
  pen,
  eraserPartial,
  eraserFull,
  shape,
  text,
  laser,
  spotlight,
  curtain,
  ruler,
  protractor,
  compass,
}

class BoardPoint {
  final double x;
  final double y;
  final double pressure;
  final int timestampMs;

  const BoardPoint({
    required this.x,
    required this.y,
    this.pressure = 0.5,
    this.timestampMs = 0,
  });

  Offset get offset => Offset(x, y);

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'p': pressure,
        't': timestampMs,
      };

  factory BoardPoint.fromJson(Map<String, dynamic> json) => BoardPoint(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        pressure: (json['p'] as num?)?.toDouble() ?? 0.5,
        timestampMs: (json['t'] as num?)?.toInt() ?? 0,
      );
}

abstract class BoardElement {
  final String id;
  final String type;
  final bool isLocked;
  final int zIndex;
  final String? groupId;
  final double rotation;
  final Offset translation;
  final double scale;
  final int createdAtMs;

  const BoardElement({
    required this.id,
    required this.type,
    this.isLocked = false,
    this.zIndex = 0,
    this.groupId,
    this.rotation = 0.0,
    this.translation = Offset.zero,
    this.scale = 1.0,
    this.createdAtMs = 0,
  });

  Rect get bounds;

  BoardElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
  });

  Map<String, dynamic> toJson();

  static BoardElement fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    switch (type) {
      case 'stroke':
        return StrokeElement.fromJson(json);
      case 'shape':
        return ShapeElement.fromJson(json);
      case 'text':
        return TextElement.fromJson(json);
      case 'image':
        return ImageElement.fromJson(json);
      case 'table':
        return TableElement.fromJson(json);
      case 'mindmap':
        return MindMapNodeElement.fromJson(json);
      case 'function_plot':
        return FunctionPlotElement.fromJson(json);
      case 'flashcard':
        return FlashcardElement.fromJson(json);
      case 'media':
        return MediaElement.fromJson(json);
      default:
        return TextElement.fromJson(json);
    }
  }
}

class StrokeElement extends BoardElement {
  final List<BoardPoint> points;
  final int colorValue;
  final double strokeWidth;
  final double opacity;
  final PenType penType;

  const StrokeElement({
    required super.id,
    required this.points,
    required this.colorValue,
    required this.strokeWidth,
    this.opacity = 1.0,
    this.penType = PenType.normal,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'stroke');

  @override
  Rect get bounds {
    if (points.isEmpty) return Rect.zero;
    double minX = points.first.x, maxX = points.first.x;
    double minY = points.first.y, maxY = points.first.y;
    for (final p in points) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY)
        .shift(translation)
        .inflate(strokeWidth);
  }

  @override
  StrokeElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    List<BoardPoint>? points,
  }) {
    return StrokeElement(
      id: id,
      points: points ?? this.points,
      colorValue: colorValue,
      strokeWidth: strokeWidth,
      opacity: opacity,
      penType: penType,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'points': points.map((e) => e.toJson()).toList(),
        'color': colorValue,
        'width': strokeWidth,
        'opacity': opacity,
        'penType': penType.name,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory StrokeElement.fromJson(Map<String, dynamic> json) => StrokeElement(
        id: json['id'] as String,
        points: (json['points'] as List<dynamic>)
            .map((e) => BoardPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
        colorValue: json['color'] as int,
        strokeWidth: (json['width'] as num).toDouble(),
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        penType: PenType.values.firstWhere(
          (e) => e.name == json['penType'],
          orElse: () => PenType.normal,
        ),
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class ShapeElement extends BoardElement {
  final ShapeType shapeType;
  final Offset start;
  final Offset end;
  final int strokeColorValue;
  final int? fillColorValue;
  final double strokeWidth;
  final double opacity;
  final bool dashed;
  final String? label;

  const ShapeElement({
    required super.id,
    required this.shapeType,
    required this.start,
    required this.end,
    required this.strokeColorValue,
    this.fillColorValue,
    this.strokeWidth = 3.0,
    this.opacity = 1.0,
    this.dashed = false,
    this.label,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'shape');

  @override
  Rect get bounds =>
      Rect.fromPoints(start, end).shift(translation).inflate(strokeWidth);

  @override
  ShapeElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    Offset? start,
    Offset? end,
    int? strokeColorValue,
    int? fillColorValue,
    double? strokeWidth,
    String? label,
  }) {
    return ShapeElement(
      id: id,
      shapeType: shapeType,
      start: start ?? this.start,
      end: end ?? this.end,
      strokeColorValue: strokeColorValue ?? this.strokeColorValue,
      fillColorValue: fillColorValue ?? this.fillColorValue,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      opacity: opacity,
      dashed: dashed,
      label: label ?? this.label,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'shapeType': shapeType.name,
        'sx': start.dx,
        'sy': start.dy,
        'ex': end.dx,
        'ey': end.dy,
        'strokeColor': strokeColorValue,
        'fillColor': fillColorValue,
        'strokeWidth': strokeWidth,
        'opacity': opacity,
        'dashed': dashed,
        'label': label,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory ShapeElement.fromJson(Map<String, dynamic> json) => ShapeElement(
        id: json['id'] as String,
        shapeType: ShapeType.values.firstWhere(
          (e) => e.name == json['shapeType'],
          orElse: () => ShapeType.rectangle,
        ),
        start: Offset(
          (json['sx'] as num).toDouble(),
          (json['sy'] as num).toDouble(),
        ),
        end: Offset(
          (json['ex'] as num).toDouble(),
          (json['ey'] as num).toDouble(),
        ),
        strokeColorValue: json['strokeColor'] as int,
        fillColorValue: json['fillColor'] as int?,
        strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 3.0,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        dashed: json['dashed'] as bool? ?? false,
        label: json['label'] as String?,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class TextElement extends BoardElement {
  final String text;
  final Offset position;
  final Size size;
  final double fontSize;
  final String fontFamily;
  final int colorValue;
  final bool isBold;
  final bool isItalic;
  final bool isUnderline;
  final bool isRtl;
  final bool isMathEquation;
  final String listStyle; // 'none', 'bullet', 'numbered'
  final double lineHeight;

  const TextElement({
    required super.id,
    required this.text,
    required this.position,
    this.size = const Size(260, 80),
    this.fontSize = 20.0,
    this.fontFamily = 'Roboto',
    this.colorValue = 0xFF0F172A,
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.isRtl = true,
    this.isMathEquation = false,
    this.listStyle = 'none',
    this.lineHeight = 1.4,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'text');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  TextElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    String? text,
    Offset? position,
    Size? size,
    double? fontSize,
    int? colorValue,
    bool? isBold,
    bool? isItalic,
    bool? isUnderline,
    bool? isRtl,
    bool? isMathEquation,
  }) {
    return TextElement(
      id: id,
      text: text ?? this.text,
      position: position ?? this.position,
      size: size ?? this.size,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily,
      colorValue: colorValue ?? this.colorValue,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isUnderline: isUnderline ?? this.isUnderline,
      isRtl: isRtl ?? this.isRtl,
      isMathEquation: isMathEquation ?? this.isMathEquation,
      listStyle: listStyle,
      lineHeight: lineHeight,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'text': text,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'fontSize': fontSize,
        'fontFamily': fontFamily,
        'color': colorValue,
        'isBold': isBold,
        'isItalic': isItalic,
        'isUnderline': isUnderline,
        'isRtl': isRtl,
        'isMathEquation': isMathEquation,
        'listStyle': listStyle,
        'lineHeight': lineHeight,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory TextElement.fromJson(Map<String, dynamic> json) => TextElement(
        id: json['id'] as String,
        text: json['text'] as String? ?? '',
        position: Offset(
          (json['px'] as num?)?.toDouble() ?? 100,
          (json['py'] as num?)?.toDouble() ?? 100,
        ),
        size: Size(
          (json['w'] as num?)?.toDouble() ?? 260,
          (json['h'] as num?)?.toDouble() ?? 80,
        ),
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 20.0,
        fontFamily: json['fontFamily'] as String? ?? 'Roboto',
        colorValue: json['color'] as int? ?? 0xFF0F172A,
        isBold: json['isBold'] as bool? ?? false,
        isItalic: json['isItalic'] as bool? ?? false,
        isUnderline: json['isUnderline'] as bool? ?? false,
        isRtl: json['isRtl'] as bool? ?? true,
        isMathEquation: json['isMathEquation'] as bool? ?? false,
        listStyle: json['listStyle'] as String? ?? 'none',
        lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.4,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class ImageElement extends BoardElement {
  final String imagePath;
  final Offset position;
  final Size size;
  final double opacity;
  final Rect? cropRect;
  final String? sourceDocumentName;
  final int? sourcePageIndex;

  const ImageElement({
    required super.id,
    required this.imagePath,
    required this.position,
    required this.size,
    this.opacity = 1.0,
    this.cropRect,
    this.sourceDocumentName,
    this.sourcePageIndex,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'image');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  ImageElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    Rect? cropRect,
    Size? size,
  }) {
    return ImageElement(
      id: id,
      imagePath: imagePath,
      position: position,
      size: size ?? this.size,
      opacity: opacity,
      cropRect: cropRect ?? this.cropRect,
      sourceDocumentName: sourceDocumentName,
      sourcePageIndex: sourcePageIndex,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'imagePath': imagePath,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'opacity': opacity,
        'crop': cropRect == null
            ? null
            : [cropRect!.left, cropRect!.top, cropRect!.width, cropRect!.height],
        'sourceDoc': sourceDocumentName,
        'sourcePage': sourcePageIndex,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory ImageElement.fromJson(Map<String, dynamic> json) {
    final crop = json['crop'] as List<dynamic>?;
    return ImageElement(
      id: json['id'] as String,
      imagePath: json['imagePath'] as String,
      position: Offset(
        (json['px'] as num).toDouble(),
        (json['py'] as num).toDouble(),
      ),
      size: Size(
        (json['w'] as num).toDouble(),
        (json['h'] as num).toDouble(),
      ),
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      cropRect: crop == null
          ? null
          : Rect.fromLTWH(
              (crop[0] as num).toDouble(),
              (crop[1] as num).toDouble(),
              (crop[2] as num).toDouble(),
              (crop[3] as num).toDouble(),
            ),
      sourceDocumentName: json['sourceDoc'] as String?,
      sourcePageIndex: json['sourcePage'] as int?,
      isLocked: json['isLocked'] as bool? ?? false,
      zIndex: json['zIndex'] as int? ?? 0,
      groupId: json['groupId'] as String?,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
      translation: Offset(
        (json['tx'] as num?)?.toDouble() ?? 0.0,
        (json['ty'] as num?)?.toDouble() ?? 0.0,
      ),
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      createdAtMs: json['createdAtMs'] as int? ?? 0,
    );
  }
}

class TableElement extends BoardElement {
  final Offset position;
  final int rows;
  final int cols;
  final double cellWidth;
  final double cellHeight;
  final List<List<String>> cells;
  final int headerColorValue;
  final int borderColorValue;

  const TableElement({
    required super.id,
    required this.position,
    required this.rows,
    required this.cols,
    this.cellWidth = 110,
    this.cellHeight = 42,
    required this.cells,
    this.headerColorValue = 0xFF2563EB,
    this.borderColorValue = 0xFF94A3B8,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'table');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        cols * cellWidth * scale,
        rows * cellHeight * scale,
      );

  @override
  TableElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    List<List<String>>? cells,
  }) {
    return TableElement(
      id: id,
      position: position,
      rows: rows,
      cols: cols,
      cellWidth: cellWidth,
      cellHeight: cellHeight,
      cells: cells ?? this.cells,
      headerColorValue: headerColorValue,
      borderColorValue: borderColorValue,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'px': position.dx,
        'py': position.dy,
        'rows': rows,
        'cols': cols,
        'cw': cellWidth,
        'ch': cellHeight,
        'cells': cells,
        'headerColor': headerColorValue,
        'borderColor': borderColorValue,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory TableElement.fromJson(Map<String, dynamic> json) => TableElement(
        id: json['id'] as String,
        position: Offset(
          (json['px'] as num).toDouble(),
          (json['py'] as num).toDouble(),
        ),
        rows: json['rows'] as int,
        cols: json['cols'] as int,
        cellWidth: (json['cw'] as num?)?.toDouble() ?? 110,
        cellHeight: (json['ch'] as num?)?.toDouble() ?? 42,
        cells: (json['cells'] as List<dynamic>)
            .map((r) => (r as List<dynamic>).map((c) => c.toString()).toList())
            .toList(),
        headerColorValue: json['headerColor'] as int? ?? 0xFF2563EB,
        borderColorValue: json['borderColor'] as int? ?? 0xFF94A3B8,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class MindMapNodeElement extends BoardElement {
  final String text;
  final Offset position;
  final Size size;
  final int colorValue;
  final String? parentId;

  const MindMapNodeElement({
    required super.id,
    required this.text,
    required this.position,
    this.size = const Size(160, 56),
    this.colorValue = 0xFF2563EB,
    this.parentId,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'mindmap');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  MindMapNodeElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    String? text,
  }) {
    return MindMapNodeElement(
      id: id,
      text: text ?? this.text,
      position: position,
      size: size,
      colorValue: colorValue,
      parentId: parentId,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'text': text,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'color': colorValue,
        'parentId': parentId,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory MindMapNodeElement.fromJson(Map<String, dynamic> json) =>
      MindMapNodeElement(
        id: json['id'] as String,
        text: json['text'] as String? ?? '',
        position: Offset(
          (json['px'] as num).toDouble(),
          (json['py'] as num).toDouble(),
        ),
        size: Size(
          (json['w'] as num?)?.toDouble() ?? 160,
          (json['h'] as num?)?.toDouble() ?? 56,
        ),
        colorValue: json['color'] as int? ?? 0xFF2563EB,
        parentId: json['parentId'] as String?,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class FunctionPlotElement extends BoardElement {
  final String expression;
  final Offset position;
  final Size size;
  final double xMin;
  final double xMax;
  final double yMin;
  final double yMax;
  final int lineColorValue;

  const FunctionPlotElement({
    required super.id,
    required this.expression,
    required this.position,
    this.size = const Size(360, 280),
    this.xMin = -10,
    this.xMax = 10,
    this.yMin = -10,
    this.yMax = 10,
    this.lineColorValue = 0xFFDC2626,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'function_plot');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  FunctionPlotElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    String? expression,
  }) {
    return FunctionPlotElement(
      id: id,
      expression: expression ?? this.expression,
      position: position,
      size: size,
      xMin: xMin,
      xMax: xMax,
      yMin: yMin,
      yMax: yMax,
      lineColorValue: lineColorValue,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'expr': expression,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'xMin': xMin,
        'xMax': xMax,
        'yMin': yMin,
        'yMax': yMax,
        'lineColor': lineColorValue,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory FunctionPlotElement.fromJson(Map<String, dynamic> json) =>
      FunctionPlotElement(
        id: json['id'] as String,
        expression: json['expr'] as String? ?? 'x^2',
        position: Offset(
          (json['px'] as num).toDouble(),
          (json['py'] as num).toDouble(),
        ),
        size: Size(
          (json['w'] as num?)?.toDouble() ?? 360,
          (json['h'] as num?)?.toDouble() ?? 280,
        ),
        xMin: (json['xMin'] as num?)?.toDouble() ?? -10,
        xMax: (json['xMax'] as num?)?.toDouble() ?? 10,
        yMin: (json['yMin'] as num?)?.toDouble() ?? -10,
        yMax: (json['yMax'] as num?)?.toDouble() ?? 10,
        lineColorValue: json['lineColor'] as int? ?? 0xFFDC2626,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class FlashcardElement extends BoardElement {
  final String question;
  final String answer;
  final bool isFlipped;
  final Offset position;
  final Size size;
  final int colorValue;

  const FlashcardElement({
    required super.id,
    required this.question,
    required this.answer,
    this.isFlipped = false,
    required this.position,
    this.size = const Size(240, 150),
    this.colorValue = 0xFFFEF3C7,
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'flashcard');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  FlashcardElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
    bool? isFlipped,
  }) {
    return FlashcardElement(
      id: id,
      question: question,
      answer: answer,
      isFlipped: isFlipped ?? this.isFlipped,
      position: position,
      size: size,
      colorValue: colorValue,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'q': question,
        'a': answer,
        'flipped': isFlipped,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'color': colorValue,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory FlashcardElement.fromJson(Map<String, dynamic> json) =>
      FlashcardElement(
        id: json['id'] as String,
        question: json['q'] as String? ?? '',
        answer: json['a'] as String? ?? '',
        isFlipped: json['flipped'] as bool? ?? false,
        position: Offset(
          (json['px'] as num).toDouble(),
          (json['py'] as num).toDouble(),
        ),
        size: Size(
          (json['w'] as num?)?.toDouble() ?? 240,
          (json['h'] as num?)?.toDouble() ?? 150,
        ),
        colorValue: json['color'] as int? ?? 0xFFFEF3C7,
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class MediaElement extends BoardElement {
  final String mediaType; // 'audio', 'video', 'link'
  final String pathOrUrl;
  final String title;
  final Offset position;
  final Size size;

  const MediaElement({
    required super.id,
    required this.mediaType,
    required this.pathOrUrl,
    required this.title,
    required this.position,
    this.size = const Size(280, 90),
    super.isLocked,
    super.zIndex,
    super.groupId,
    super.rotation,
    super.translation,
    super.scale,
    super.createdAtMs,
  }) : super(type: 'media');

  @override
  Rect get bounds => Rect.fromLTWH(
        position.dx + translation.dx,
        position.dy + translation.dy,
        size.width * scale,
        size.height * scale,
      );

  @override
  MediaElement copyWithBase({
    bool? isLocked,
    int? zIndex,
    String? groupId,
    bool clearGroupId = false,
    double? rotation,
    Offset? translation,
    double? scale,
  }) {
    return MediaElement(
      id: id,
      mediaType: mediaType,
      pathOrUrl: pathOrUrl,
      title: title,
      position: position,
      size: size,
      isLocked: isLocked ?? this.isLocked,
      zIndex: zIndex ?? this.zIndex,
      groupId: clearGroupId ? null : (groupId ?? this.groupId),
      rotation: rotation ?? this.rotation,
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
      createdAtMs: createdAtMs,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'mediaType': mediaType,
        'pathOrUrl': pathOrUrl,
        'title': title,
        'px': position.dx,
        'py': position.dy,
        'w': size.width,
        'h': size.height,
        'isLocked': isLocked,
        'zIndex': zIndex,
        'groupId': groupId,
        'rotation': rotation,
        'tx': translation.dx,
        'ty': translation.dy,
        'scale': scale,
        'createdAtMs': createdAtMs,
      };

  factory MediaElement.fromJson(Map<String, dynamic> json) => MediaElement(
        id: json['id'] as String,
        mediaType: json['mediaType'] as String? ?? 'audio',
        pathOrUrl: json['pathOrUrl'] as String? ?? '',
        title: json['title'] as String? ?? 'Media',
        position: Offset(
          (json['px'] as num).toDouble(),
          (json['py'] as num).toDouble(),
        ),
        size: Size(
          (json['w'] as num?)?.toDouble() ?? 280,
          (json['h'] as num?)?.toDouble() ?? 90,
        ),
        isLocked: json['isLocked'] as bool? ?? false,
        zIndex: json['zIndex'] as int? ?? 0,
        groupId: json['groupId'] as String?,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
        translation: Offset(
          (json['tx'] as num?)?.toDouble() ?? 0.0,
          (json['ty'] as num?)?.toDouble() ?? 0.0,
        ),
        scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}

class BoardPage {
  final String id;
  final String title;
  final BackgroundType backgroundType;
  final List<BoardElement> elements;
  final String? audioRecordingPath;

  const BoardPage({
    required this.id,
    required this.title,
    this.backgroundType = BackgroundType.grid,
    this.elements = const [],
    this.audioRecordingPath,
  });

  BoardPage copyWith({
    String? title,
    BackgroundType? backgroundType,
    List<BoardElement>? elements,
    String? audioRecordingPath,
  }) {
    return BoardPage(
      id: id,
      title: title ?? this.title,
      backgroundType: backgroundType ?? this.backgroundType,
      elements: elements ?? this.elements,
      audioRecordingPath: audioRecordingPath ?? this.audioRecordingPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'bg': backgroundType.name,
        'elements': elements.map((e) => e.toJson()).toList(),
        'audio': audioRecordingPath,
      };

  factory BoardPage.fromJson(Map<String, dynamic> json) => BoardPage(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'صفحة',
        backgroundType: BackgroundType.values.firstWhere(
          (e) => e.name == json['bg'],
          orElse: () => BackgroundType.grid,
        ),
        elements: (json['elements'] as List<dynamic>? ?? [])
            .map((e) => BoardElement.fromJson(e as Map<String, dynamic>))
            .toList(),
        audioRecordingPath: json['audio'] as String?,
      );
}

class BoardSnapshot {
  final String id;
  final String label;
  final int timestampMs;
  final List<BoardPage> pages;

  const BoardSnapshot({
    required this.id,
    required this.label,
    required this.timestampMs,
    required this.pages,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'ts': timestampMs,
        'pages': pages.map((e) => e.toJson()).toList(),
      };

  factory BoardSnapshot.fromJson(Map<String, dynamic> json) => BoardSnapshot(
        id: json['id'] as String,
        label: json['label'] as String,
        timestampMs: json['ts'] as int,
        pages: (json['pages'] as List<dynamic>)
            .map((e) => BoardPage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BoardProject {
  final String id;
  final String title;
  final String? folderId;
  final List<BoardPage> pages;
  final List<BoardSnapshot> snapshots;
  final int createdAtMs;
  final int updatedAtMs;

  const BoardProject({
    required this.id,
    required this.title,
    this.folderId,
    required this.pages,
    this.snapshots = const [],
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  BoardProject copyWith({
    String? title,
    String? folderId,
    bool clearFolder = false,
    List<BoardPage>? pages,
    List<BoardSnapshot>? snapshots,
    int? updatedAtMs,
  }) {
    return BoardProject(
      id: id,
      title: title ?? this.title,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      pages: pages ?? this.pages,
      snapshots: snapshots ?? this.snapshots,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'folderId': folderId,
        'pages': pages.map((e) => e.toJson()).toList(),
        'snapshots': snapshots.map((e) => e.toJson()).toList(),
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };

  factory BoardProject.fromJson(Map<String, dynamic> json) => BoardProject(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'سبورة بدون عنوان',
        folderId: json['folderId'] as String?,
        pages: (json['pages'] as List<dynamic>)
            .map((e) => BoardPage.fromJson(e as Map<String, dynamic>))
            .toList(),
        snapshots: (json['snapshots'] as List<dynamic>? ?? [])
            .map((e) => BoardSnapshot.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAtMs: json['createdAtMs'] as int? ?? 0,
        updatedAtMs: json['updatedAtMs'] as int? ?? 0,
      );
}

class BoardFolder {
  final String id;
  final String name;
  final int colorValue;
  final int createdAtMs;

  const BoardFolder({
    required this.id,
    required this.name,
    this.colorValue = 0xFF2563EB,
    required this.createdAtMs,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': colorValue,
        'createdAtMs': createdAtMs,
      };

  factory BoardFolder.fromJson(Map<String, dynamic> json) => BoardFolder(
        id: json['id'] as String,
        name: json['name'] as String,
        colorValue: json['color'] as int? ?? 0xFF2563EB,
        createdAtMs: json['createdAtMs'] as int? ?? 0,
      );
}
