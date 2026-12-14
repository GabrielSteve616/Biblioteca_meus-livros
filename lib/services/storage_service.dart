import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../data/library_database.dart';

class StorageService {
  Future<Directory> root() async {
    final base = await getApplicationDocumentsDirectory();
    final root = Directory(p.join(base.path, 'BibliotecaDigital'));
    for (final name in [
      'Livros',
      'Mangas',
      'Quadrinhos',
      'Capas',
      'Lombadas',
      'Dados',
      'Cache',
    ]) {
      await Directory(p.join(root.path, name)).create(recursive: true);
    }
    return root;
  }

  Future<String> addFile(
    PlatformFile selected,
    String bookId,
    String category,
  ) async {
    final sourcePath = selected.path;
    if (sourcePath == null) {
      throw Exception('Não foi possível acessar o arquivo.');
    }
    final source = File(sourcePath);
    final extension = p.extension(selected.name).toLowerCase();
    if (!['.pdf', '.epub', '.cbz'].contains(extension)) {
      throw Exception('Formato não suportado.');
    }
    final hash = (await sha256.bind(source.openRead()).first).toString();
    final db = LibraryDatabase.instance.db;
    if ((await db.query(
      'files',
      where: 'hash = ?',
      whereArgs: [hash],
    )).isNotEmpty) {
      throw const DuplicateFileException();
    }
    final folder = category == 'Mangás'
        ? 'Mangas'
        : category == 'Quadrinhos'
        ? 'Quadrinhos'
        : 'Livros';
    final relative = p.join(folder, bookId, '${const Uuid().v4()}$extension');
    final dest = File(p.join((await root()).path, relative));
    await dest.parent.create(recursive: true);
    try {
      await source.copy(dest.path);
      await db.insert('files', {
        'id': const Uuid().v4(),
        'book_id': bookId,
        'relative_path': relative,
        'hash': hash,
      });
    } catch (_) {
      if (await dest.exists()) await dest.delete();
      rethrow;
    }
    return relative;
  }

  Future<String> absolute(String relative) async =>
      p.join((await root()).path, relative);
}

class DuplicateFileException implements Exception {
  const DuplicateFileException();
  @override
  String toString() => 'Este arquivo já está na biblioteca.';
}
