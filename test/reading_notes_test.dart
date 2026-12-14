import 'package:biblioteca_livros/data/library_database.dart';
import 'package:biblioteca_livros/screens/reading_notes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test(
    'migra a biblioteca anterior preservando livros e marcando campos vazios',
    () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await db.execute(
        'CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT NOT NULL, status TEXT NOT NULL)',
      );
      await db.insert('books', {
        'id': '1',
        'title': 'Livro existente',
        'status': 'Lendo',
      });
      await LibraryDatabase.upgrade(db, 2, 3);
      final row = (await db.query('books')).single;
      expect(row['title'], 'Livro existente');
      expect(row['status'], 'Lendo');
      expect(row['notes'], '');
      expect(row['physical_page'], 0);
      await db.close();
    },
  );
  test('migra dados de leitura para a versão do catálogo atualizado', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(
      "CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, notes TEXT, physical_page INTEGER, status TEXT)",
    );
    await db.insert('books', {
      'id': 'x',
      'title': 'Livro',
      'notes': 'Anotação',
      'physical_page': 42,
      'status': 'Lendo',
    });
    await LibraryDatabase.upgrade(db, 3, 4);
    final row = (await db.query('books')).single;
    expect(row['notes'], 'Anotação');
    expect(row['physical_page'], 42);
    expect(row['genre'], '');
    expect(row['source_editorial'], '');
    await db.close();
  });
  testWidgets('salva situação, página e anotações no livro', (tester) async {
    Map<String, Object?>? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingNotesScreen(
          book: const {'id': '1', 'title': 'Livro', 'status': 'Não iniciado'},
          onSave: (data) async {
            saved = data;
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip('Já li'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '85');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Trecho interessante',
    );
    await tester.ensureVisible(find.text('Salvar leitura'));
    await tester.tap(find.text('Salvar leitura'));
    await tester.pumpAndSettle();
    expect(saved?['status'], 'Concluído');
    expect(saved?['physical_page'], 85);
    expect(saved?['notes'], 'Trecho interessante');
  });
}
