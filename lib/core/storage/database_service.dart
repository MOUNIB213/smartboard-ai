import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/board_models.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._();
  DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'smartboard_ai.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE folders (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            color INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE projects (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            folder_id TEXT,
            data_json TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<List<BoardFolder>> getFolders() async {
    final db = await database;
    final rows = await db.query('folders', orderBy: 'created_at DESC');
    return rows
        .map((r) => BoardFolder(
              id: r['id'] as String,
              name: r['name'] as String,
              colorValue: r['color'] as int,
              createdAtMs: r['created_at'] as int,
            ))
        .toList();
  }

  Future<void> saveFolder(BoardFolder folder) async {
    final db = await database;
    await db.insert(
      'folders',
      {
        'id': folder.id,
        'name': folder.name,
        'color': folder.colorValue,
        'created_at': folder.createdAtMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteFolder(String folderId) async {
    final db = await database;
    await db.update('projects', {'folder_id': null},
        where: 'folder_id = ?', whereArgs: [folderId]);
    await db.delete('folders', where: 'id = ?', whereArgs: [folderId]);
  }

  Future<List<BoardProject>> getProjects({String? query, String? folderId}) async {
    final db = await database;
    final rows = await db.query('projects', orderBy: 'updated_at DESC');
    final list = rows
        .map((r) => BoardProject.fromJson(
              jsonDecode(r['data_json'] as String) as Map<String, dynamic>,
            ))
        .toList();

    return list.where((proj) {
      if (folderId != null && proj.folderId != folderId) return false;
      if (query != null && query.trim().isNotEmpty) {
        final q = query.toLowerCase();
        if (proj.title.toLowerCase().contains(q)) return true;
        for (final page in proj.pages) {
          for (final el in page.elements) {
            if (el is TextElement && el.text.toLowerCase().contains(q)) {
              return true;
            }
          }
        }
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> saveProject(BoardProject project) async {
    final db = await database;
    await db.insert(
      'projects',
      {
        'id': project.id,
        'title': project.title,
        'folder_id': project.folderId,
        'data_json': jsonEncode(project.toJson()),
        'created_at': project.createdAtMs,
        'updated_at': project.updatedAtMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteProject(String id) async {
    final db = await database;
    await db.delete('projects', where: 'id = ?', whereArgs: [id]);
  }

  Future<File> exportProjectBackup(BoardProject project) async {
    final dir = await getTemporaryDirectory();
    final archive = Archive();
    final jsonBytes = utf8.encode(jsonEncode(project.toJson()));
    archive.addFile(ArchiveFile('project.json', jsonBytes.length, jsonBytes));

    // Bundle referenced local image/audio assets
    for (final page in project.pages) {
      for (final el in page.elements) {
        if (el is ImageElement) {
          final f = File(el.imagePath);
          if (await f.exists()) {
            final bytes = await f.readAsBytes();
            archive.addFile(ArchiveFile('assets/${p.basename(f.path)}', bytes.length, bytes));
          }
        }
      }
    }

    final zipData = ZipEncoder().encode(archive)!;
    final outFile = File(p.join(dir.path, '${project.title.replaceAll(' ', '_')}.sbai'));
    await outFile.writeAsBytes(zipData);
    return outFile;
  }

  Future<BoardProject?> importProjectBackup(File sbaiFile) async {
    final bytes = await sbaiFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final projFile = archive.findFile('project.json');
    if (projFile == null) return null;
    final jsonStr = utf8.decode(projFile.content as List<int>);
    final proj = BoardProject.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    await saveProject(proj);
    return proj;
  }
}
