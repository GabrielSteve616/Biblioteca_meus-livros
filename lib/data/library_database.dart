import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class LibraryDatabase {
  LibraryDatabase._();
  static final instance = LibraryDatabase._();
  late Database db;
  Future<void> open() async {
    db = await openDatabase(
      p.join(await getDatabasesPath(), 'biblioteca.db'),
      version: 5,
      onCreate: (db, version) async {
        await db.execute(
          '''CREATE TABLE books (
          id TEXT PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL DEFAULT '',
          publisher TEXT NOT NULL DEFAULT '', description TEXT NOT NULL DEFAULT '',
          language TEXT NOT NULL DEFAULT '', isbn TEXT NOT NULL DEFAULT '',
          category TEXT NOT NULL DEFAULT 'Livros', series TEXT NOT NULL DEFAULT '',
          volume TEXT NOT NULL DEFAULT '', cover TEXT NOT NULL DEFAULT '',
          catalog_photo TEXT NOT NULL DEFAULT '',
          source TEXT NOT NULL DEFAULT 'Manual', favorite INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'Não iniciado', page INTEGER NOT NULL DEFAULT 0,
          pages INTEGER NOT NULL DEFAULT 0, notes TEXT NOT NULL DEFAULT '',
          physical_page INTEGER NOT NULL DEFAULT 0, genre TEXT NOT NULL DEFAULT '', publication_year TEXT NOT NULL DEFAULT '', total_pages TEXT NOT NULL DEFAULT '', verification TEXT NOT NULL DEFAULT '', catalog_number TEXT NOT NULL DEFAULT '', original_filename TEXT NOT NULL DEFAULT '', source_research TEXT NOT NULL DEFAULT '', source_editorial TEXT NOT NULL DEFAULT '', added TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE files (id TEXT PRIMARY KEY, book_id TEXT NOT NULL,
          relative_path TEXT NOT NULL, hash TEXT NOT NULL UNIQUE,
          FOREIGN KEY(book_id) REFERENCES books(id) ON DELETE CASCADE)''',
        );
      },
      onUpgrade: upgrade,
      onOpen: (db) => db.execute(
        'CREATE TABLE IF NOT EXISTS reading_positions (file_id TEXT PRIMARY KEY, location TEXT NOT NULL, FOREIGN KEY(file_id) REFERENCES files(id) ON DELETE CASCADE)',
      ),
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
  }

  static Future<void> upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        'CREATE TABLE reading_positions (file_id TEXT PRIMARY KEY, location TEXT NOT NULL, FOREIGN KEY(file_id) REFERENCES files(id) ON DELETE CASCADE)',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE books ADD COLUMN notes TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE books ADD COLUMN physical_page INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 4 && newVersion >= 4) {
      for (final column in [
        'genre',
        'publication_year',
        'total_pages',
        'verification',
        'catalog_number',
        'original_filename',
        'source_research',
        'source_editorial',
      ]) {
        await db.execute(
          "ALTER TABLE books ADD COLUMN $column TEXT NOT NULL DEFAULT ''",
        );
      }
    }
    if (oldVersion < 5 && newVersion >= 5) {
      await db.execute(
        "ALTER TABLE books ADD COLUMN catalog_photo TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  Future<List<Map<String, Object?>>> all() =>
      db.query('books', orderBy: 'title COLLATE NOCASE');
  Future<String> save(Map<String, Object?> book) async {
    final data = Map<String, Object?>.from(book);
    final id = (data['id'] as String?) ?? const Uuid().v4();
    data['id'] = id;
    data.putIfAbsent('added', () => DateTime.now().toIso8601String());
    await db.insert(
      'books',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  Future<void> update(String id, Map<String, Object?> values) async {
    await db.update('books', values, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(String id) async =>
      db.delete('books', where: 'id = ?', whereArgs: [id]);
  Future<List<Map<String, Object?>>> files(String id) =>
      db.query('files', where: 'book_id = ?', whereArgs: [id]);
}
