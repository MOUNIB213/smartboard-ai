import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import '../../core/models/board_models.dart';

class FileImportService {
  static final _uuid = const Uuid();
  static final _imagePicker = ImagePicker();

  static Future<List<ImageElement>> pickImagesFromGallery({bool multiple = true}) async {
    final files = multiple
        ? await _imagePicker.pickMultiImage(imageQuality: 95)
        : [await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 95)]
            .whereType<XFile>()
            .toList();

    final elements = <ImageElement>[];
    double offset = 80;
    for (final file in files) {
      elements.add(
        ImageElement(
          id: _uuid.v4(),
          imagePath: file.path,
          position: Offset(offset, offset),
          size: const Size(320, 240),
          sourceDocumentName: p.basename(file.path),
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      offset += 36;
    }
    return elements;
  }

  static Future<ImageElement?> captureImageFromCamera() async {
    final file = await _imagePicker.pickImage(source: ImageSource.camera, imageQuality: 95);
    if (file == null) return null;
    return ImageElement(
      id: _uuid.v4(),
      imagePath: file.path,
      position: const Offset(100, 100),
      size: const Size(340, 260),
      sourceDocumentName: 'Camera_${p.basename(file.path)}',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static Future<List<BoardElement>> pickAndImportDocument() async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'pptx', 'xlsx', 'txt', 'svg', 'png', 'jpg', 'jpeg'],
    );
    if (res == null || res.files.single.path == null) return [];

    final file = File(res.files.single.path!);
    final ext = p.extension(file.path).toLowerCase();
    final name = p.basename(file.path);

    if (ext == '.png' || ext == '.jpg' || ext == '.jpeg') {
      return [
        ImageElement(
          id: _uuid.v4(),
          imagePath: file.path,
          position: const Offset(80, 80),
          size: const Size(360, 270),
          sourceDocumentName: name,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      ];
    }

    if (ext == '.pdf') {
      return _importPdfAsImages(file, name);
    }

    if (ext == '.txt' || ext == '.svg') {
      final text = await file.readAsString();
      return [
        TextElement(
          id: _uuid.v4(),
          text: ext == '.svg' ? '[SVG: $name]\n${text.substring(0, text.length.clamp(0, 400))}' : text,
          position: const Offset(90, 90),
          size: const Size(420, 260),
          fontSize: 16,
          isRtl: true,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      ];
    }

    if (ext == '.docx' || ext == '.pptx' || ext == '.xlsx') {
      return _importOfficeXmlDocument(file, ext, name);
    }

    return [];
  }

  static Future<List<BoardElement>> _importPdfAsImages(File file, String name) async {
    final doc = await PdfDocument.openFile(file.path);
    final tempDir = await getApplicationDocumentsDirectory();
    final List<BoardElement> elements = [];
    final maxPages = doc.pagesCount.clamp(1, 12);

    for (int i = 1; i <= maxPages; i++) {
      final page = await doc.getPage(i);
      final rendered = await page.render(
        width: page.width * 2,
        height: page.height * 2,
        format: PdfPageImageFormat.png,
      );
      await page.close();
      if (rendered != null) {
        final outFile = File(p.join(tempDir.path, 'pdf_${_uuid.v4()}_p$i.png'));
        await outFile.writeAsBytes(rendered.bytes);
        elements.add(
          ImageElement(
            id: _uuid.v4(),
            imagePath: outFile.path,
            position: Offset(80, 80 + (i - 1) * 520.0),
            size: const Size(380, 490),
            sourceDocumentName: name,
            sourcePageIndex: i,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }
    }
    await doc.close();
    return elements;
  }

  static Future<List<BoardElement>> _importOfficeXmlDocument(
      File file, String ext, String name) async {
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final buffer = StringBuffer('📄 $name\n\n');

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final n = entry.name;
      final isDocXml = ext == '.docx' && n == 'word/document.xml';
      final isSlideXml = ext == '.pptx' && n.startsWith('ppt/slides/slide') && n.endsWith('.xml');
      final isSheetXml = ext == '.xlsx' && n == 'xl/sharedStrings.xml';

      if (isDocXml || isSlideXml || isSheetXml) {
        final xmlStr = utf8.decode(entry.content as List<int>, allowMalformed: true);
        final doc = XmlDocument.parse(xmlStr);
        final texts = doc.descendants
            .whereType<XmlElement>()
            .where((e) => e.name.local == 't')
            .map((e) => e.innerText.trim())
            .where((s) => s.isNotEmpty);
        if (isSlideXml) buffer.writeln('--- شريحة ---');
        buffer.writeln(texts.join(' '));
      }
    }

    return [
      TextElement(
        id: _uuid.v4(),
        text: buffer.toString().trim(),
        position: const Offset(100, 100),
        size: const Size(460, 320),
        fontSize: 16,
        isRtl: true,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
  }
}
