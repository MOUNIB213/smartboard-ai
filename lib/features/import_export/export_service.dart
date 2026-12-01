import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../core/models/board_models.dart';

class ExportService {
  static Future<File?> captureCanvasImage(
    GlobalKey boundaryKey, {
    required String fileName,
    double pixelRatio = 2.0,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '$fileName.png'));
    await file.writeAsBytes(byteData.buffer.asUint8List());
    return file;
  }

  static Future<File> exportProjectToPdf(
    BoardProject project, {
    Uint8List? currentCanvasPng,
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    final pdf = pw.Document(title: project.title, author: 'SmartBoard AI');

    for (int i = 0; i < project.pages.length; i++) {
      final page = project.pages[i];
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('${project.title} - ${page.title}',
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 10),
                if (i == 0 && currentCanvasPng != null)
                  pw.Expanded(
                    child: pw.Center(
                      child: pw.Image(pw.MemoryImage(currentCanvasPng), fit: pw.BoxFit.contain),
                    ),
                  )
                else
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: page.elements
                        .whereType<TextElement>()
                        .map((t) => pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 6),
                              child: pw.Text(t.text),
                            ))
                        .toList(),
                  ),
              ],
            );
          },
        ),
      );
    }

    final dir = await getTemporaryDirectory();
    final outFile = File(p.join(dir.path, '${project.title.replaceAll(' ', '_')}.pdf'));
    await outFile.writeAsBytes(await pdf.save());
    return outFile;
  }

  static Future<File> exportPageToSvg(BoardPage page) async {
    final sb = StringBuffer()
      ..writeln('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">')
      ..writeln('<rect width="100%" height="100%" fill="${page.backgroundType == BackgroundType.black ? '#0B1120' : '#FFFFFF'}"/>');

    for (final el in page.elements) {
      if (el is StrokeElement && el.points.isNotEmpty) {
        final d = StringBuffer('M ${el.points.first.x} ${el.points.first.y}');
        for (int i = 1; i < el.points.length; i++) {
          d.write(' L ${el.points[i].x} ${el.points[i].y}');
        }
        final hex = '#${(el.colorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
        sb.writeln(
            '<path d="$d" fill="none" stroke="$hex" stroke-width="${el.strokeWidth}" stroke-opacity="${el.opacity}" stroke-linecap="round"/>');
      } else if (el is ShapeElement) {
        final rect = Rect.fromPoints(el.start, el.end);
        final hex = '#${(el.strokeColorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
        sb.writeln(
            '<rect x="${rect.left}" y="${rect.top}" width="${rect.width}" height="${rect.height}" fill="none" stroke="$hex" stroke-width="${el.strokeWidth}"/>');
      } else if (el is TextElement) {
        final escaped = const HtmlEscape().convert(el.text);
        sb.writeln(
            '<text x="${el.position.dx}" y="${el.position.dy + el.fontSize}" font-size="${el.fontSize}">$escaped</text>');
      }
    }
    sb.writeln('</svg>');

    final dir = await getTemporaryDirectory();
    final outFile = File(p.join(dir.path, '${page.title.replaceAll(' ', '_')}.svg'));
    await outFile.writeAsString(sb.toString());
    return outFile;
  }

  static Future<File> exportProjectToPptx(BoardProject project) async {
    final archive = Archive();
    const contentTypes = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
</Types>''';
    archive.addFile(ArchiveFile('[Content_Types].xml', contentTypes.length, utf8.encode(contentTypes)));

    final rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>''';
    archive.addFile(ArchiveFile('_rels/.rels', rels.length, utf8.encode(rels)));

    final slideIds = StringBuffer();
    final presRels = StringBuffer();
    for (int i = 0; i < project.pages.length; i++) {
      final idx = i + 1;
      slideIds.writeln('<p:sldId id="${256 + i}" r:id="rId$idx"/>');
      presRels.writeln(
          '<Relationship Id="rId$idx" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide$idx.xml"/>');

      final texts = project.pages[i].elements
          .whereType<TextElement>()
          .map((e) => const HtmlEscape().convert(e.text))
          .join(' | ');
      final slideXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/>
    <p:sp><p:nvSpPr><p:cNvPr id="2" name="Title"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr><p:nvPr/></p:nvSpPr>
      <p:spPr><a:xfrm><a:off x="457200" y="457200"/><a:ext cx="8229600" cy="4000000"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr>
      <p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>${const HtmlEscape().convert(project.pages[i].title)}: $texts</a:t></a:r></a:p></p:txBody>
    </p:sp>
  </p:spTree></p:cSld>
</p:sld>''';
      final bytes = utf8.encode(slideXml);
      archive.addFile(ArchiveFile('ppt/slides/slide$idx.xml', bytes.length, bytes));
    }

    final presXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:sldIdLst>$slideIds</p:sldIdLst>
</p:presentation>''';
    archive.addFile(ArchiveFile('ppt/presentation.xml', presXml.length, utf8.encode(presXml)));

    final presRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">$presRels</Relationships>''';
    archive.addFile(ArchiveFile('ppt/_rels/presentation.xml.rels', presRelsXml.length, utf8.encode(presRelsXml)));

    final dir = await getTemporaryDirectory();
    final outFile = File(p.join(dir.path, '${project.title.replaceAll(' ', '_')}.pptx'));
    await outFile.writeAsBytes(ZipEncoder().encode(archive)!);
    return outFile;
  }

  static Future<void> shareFile(File file, {String? subject}) async {
    await Share.shareXFiles([XFile(file.path)], subject: subject);
  }
}
