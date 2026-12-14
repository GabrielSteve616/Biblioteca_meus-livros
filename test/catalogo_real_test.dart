import 'dart:io';
import 'package:biblioteca_livros/services/catalog_import.dart';
import 'package:biblioteca_livros/data/library_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test(
    'recupera as capas do catálogo renomeado sem duplicar nem perder leitura',
    () async {
      final folder = Directory('banco de dados');
      final sheet = File(
        p.join(folder.path, 'Catalogo_de_80_livros_nome_do_arquivo.xlsx'),
      );
      final zip = File(
        p.join(folder.path, 'Capas_de_livros_80_nomes_corrigidos.zip'),
      );
      final rows = parseSpreadsheet(sheet.path);
      expect(rows, hasLength(80));
      expect(rows.first['title'], startsWith('Drácula - Edição Principis'));
      expect(rows.first['author'], 'Bram Stoker');
      expect(rows.first['_photo'], '${rows.first['title']}.jpg');
      expect(rows.first['original_filename'], 'Drácula - Bram Stoker.jpg');
      expect(rows.first['description'], contains('Transilvânia'));
      expect(rows.first['isbn'], isNull);
      expect(rows.first['source_research'], isNull);
      expect(rows.first['genre'], 'Terror gótico; suspense; clássico');
      expect(rows.first['total_pages'], '368');
      final temp = await Directory.systemTemp.createTemp('acervo_real_');
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await Directory(p.join(temp.path, 'Capas')).create();
        await db.execute(
          "CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, author TEXT, publisher TEXT, description TEXT, language TEXT, isbn TEXT, category TEXT, series TEXT, volume TEXT, source TEXT, added TEXT, cover TEXT, genre TEXT, publication_year TEXT, total_pages TEXT, verification TEXT, catalog_number TEXT, original_filename TEXT, source_research TEXT, source_editorial TEXT, notes TEXT DEFAULT '', physical_page INTEGER DEFAULT 0, status TEXT DEFAULT 'Não iniciado')",
        );
        final importer = CatalogImport(database: db, rootDirectory: temp);
        for (final row in rows) {
          await db.insert('books', {
            'id': row['catalog_number'],
            for (final field in [
              'title',
              'author',
              'series',
              'volume',
              'publisher',
              'catalog_number',
            ])
              field: row[field],
            'category': 'Livros',
          });
        }
        await LibraryDatabase.upgrade(db, 4, 5);
        final legacyIssue = rows.lastWhere(
          (row) => row['original_filename'] == 'Berserk - Volume 01.png',
        );
        final issueId = legacyIssue['catalog_number'];
        await db.update(
          'books',
          {
            'title': 'Berserk',
            'catalog_photo': legacyIssue['original_filename'],
            'notes': 'Minhas anotações',
            'physical_page': 73,
            'status': 'Lendo',
            'isbn': '9786555520002',
            'source_research': 'Fonte antiga',
          },
          where: 'id = ?',
          whereArgs: [issueId],
        );
        final first = await importer.save(rows, zip.path);
        expect(first.added, 0);
        expect(first.duplicates, 80);
        expect(first.covers, 80);
        expect(first.missing, 0);
        final saved = await db.query('books');
        expect(saved, hasLength(80));
        expect(
          saved.map((book) => book['catalog_photo']).toSet(),
          hasLength(80),
        );
        expect(
          saved.where((book) => book['category'] == 'Livros'),
          hasLength(17),
        );
        expect(
          saved.where((book) => book['category'] == 'Quadrinhos'),
          hasLength(38),
        );
        expect(
          saved.where((book) => book['category'] == 'Mangás'),
          hasLength(25),
        );
        final updated = [
          for (final row in rows.reversed)
            if (row == legacyIssue)
              {...row, 'description': 'Sinopse atualizada'}
            else
              row,
        ];
        final second = await importer.save(updated, zip.path);
        expect(second.added, 0);
        expect(second.duplicates, 80);
        expect(second.covers, 0);
        final book = (await db.query(
          'books',
          where: 'id = ?',
          whereArgs: [issueId],
        )).single;
        expect(book['catalog_photo'], legacyIssue['_photo']);
        expect(book['title'], legacyIssue['title']);
        expect(book['description'], 'Sinopse atualizada');
        expect(book['notes'], 'Minhas anotações');
        expect(book['physical_page'], 73);
        expect(book['status'], 'Lendo');
        expect(book['isbn'], '9786555520002');
        expect(book['source_research'], 'Fonte antiga');
        expect(
          await File(p.join(temp.path, book['cover'] as String)).exists(),
          isTrue,
        );
      } finally {
        await db.close();
        await temp.delete(recursive: true);
      }
    },
  );
}
