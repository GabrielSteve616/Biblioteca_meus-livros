import 'dart:io';
import 'package:archive/archive.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:biblioteca_livros/services/catalog_import.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('catalogo_teste_');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  test('lê planilha real com cabeçalhos em português', () async {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    sheet.appendRow([
      TextCellValue('Título'),
      TextCellValue('Autor'),
      TextCellValue('Descrição'),
      TextCellValue('Foto'),
      TextCellValue('Categoria'),
    ]);
    sheet.appendRow([
      TextCellValue('Dom Casmurro'),
      TextCellValue('Machado de Assis'),
      TextCellValue('Romance'),
      TextCellValue('dom.jpg'),
      TextCellValue('Livros'),
    ]);
    final file = File(p.join(dir.path, 'colecao.xlsx'));
    await file.writeAsBytes(excel.encode()!);
    final result = parseSpreadsheet(file.path);
    expect(result.single['title'], 'Dom Casmurro');
    expect(result.single['author'], 'Machado de Assis');
    expect(result.single['description'], 'Romance');
    expect(result.single['_photo'], 'dom.jpg');
  });
  test('associa foto única do ZIP e evita importar novamente', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(
      '''CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, author TEXT, publisher TEXT, description TEXT, language TEXT, isbn TEXT, category TEXT, series TEXT, volume TEXT, source TEXT, added TEXT, cover TEXT, catalog_photo TEXT, genre TEXT, publication_year TEXT, total_pages TEXT, verification TEXT, catalog_number TEXT, original_filename TEXT, source_research TEXT, source_editorial TEXT)''',
    );
    final root = Directory(p.join(dir.path, 'dados'));
    await Directory(p.join(root.path, 'Capas')).create(recursive: true);
    final archive = Archive()
      ..addFile(ArchiveFile('fotos/dom.jpg', 4, [1, 2, 3, 4]));
    final zip = File(p.join(dir.path, 'fotos.zip'));
    await zip.writeAsBytes(ZipEncoder().encode(archive));
    final rows = [
      {'title': 'Dom Casmurro', 'author': 'Machado', '_photo': 'dom.jpg'},
    ];
    final importer = CatalogImport(database: db, rootDirectory: root);
    final first = await importer.save(rows, zip.path);
    expect(first.added, 1);
    expect(first.covers, 1);
    final saved = (await db.query('books')).single;
    expect(
      await File(p.join(root.path, saved['cover'] as String)).readAsBytes(),
      [1, 2, 3, 4],
    );
    final second = await importer.save(rows, zip.path);
    expect(second.added, 0);
    expect(second.duplicates, 1);
    await db.close();
  });
  test('não escolhe entre fotos com nomes iguais', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(
      '''CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, author TEXT, publisher TEXT, description TEXT, language TEXT, isbn TEXT, category TEXT, series TEXT, volume TEXT, source TEXT, added TEXT, cover TEXT, catalog_photo TEXT, genre TEXT, publication_year TEXT, total_pages TEXT, verification TEXT, catalog_number TEXT, original_filename TEXT, source_research TEXT, source_editorial TEXT)''',
    );
    final root = Directory(p.join(dir.path, 'dados'));
    await Directory(p.join(root.path, 'Capas')).create(recursive: true);
    final archive = Archive()
      ..addFile(ArchiveFile('a/livro.jpg', 1, [1]))
      ..addFile(ArchiveFile('b/livro.png', 1, [2]));
    final zip = File(p.join(dir.path, 'fotos.zip'));
    await zip.writeAsBytes(ZipEncoder().encode(archive));
    final report = await CatalogImport(database: db, rootDirectory: root).save([
      {'title': 'Livro'},
    ], zip.path);
    expect(report.added, 1);
    expect(report.covers, 0);
    expect(report.missing, 1);
    await db.close();
  });
  test('associa capa pelo título com ponto sem duplicar o cadastro', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(
      'CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, author TEXT, publisher TEXT, description TEXT, language TEXT, isbn TEXT, category TEXT, series TEXT, volume TEXT, source TEXT, added TEXT, cover TEXT, catalog_photo TEXT, genre TEXT, publication_year TEXT, total_pages TEXT, verification TEXT, catalog_number TEXT, original_filename TEXT, source_research TEXT, source_editorial TEXT)',
    );
    final root = Directory(p.join(dir.path, 'dados'));
    await Directory(p.join(root.path, 'Capas')).create(recursive: true);
    final importer = CatalogImport(database: db, rootDirectory: root);
    final rows = [
      {'title': 'Livro - Vol. 01'},
    ];
    await importer.save(rows, null);
    final archive = Archive()
      ..addFile(ArchiveFile('Livro - Vol. 01.jpg', 2, [3, 4]));
    final zip = File(p.join(dir.path, 'fotos.zip'));
    await zip.writeAsBytes(ZipEncoder().encode(archive));
    final result = await importer.save(rows, zip.path);
    expect(result.added, 0);
    expect(result.duplicates, 1);
    expect(result.covers, 1);
    expect((await db.query('books')).single['cover'], isNotNull);
    await db.close();
  });
}
