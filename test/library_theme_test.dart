import 'package:biblioteca_livros/data/library_database.dart';
import 'package:biblioteca_livros/main.dart';
import 'package:biblioteca_livros/screens/reading_status.dart';
import 'package:biblioteca_livros/theme/book_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  for (final brightness in [Brightness.dark, Brightness.light]) {
    testWidgets('biblioteca vazia cabe na tela no tema $brightness', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final database = await tester.runAsync(() async {
        final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
        await db.execute(
          'CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT)',
        );
        return db;
      });
      LibraryDatabase.instance.db = database!;
      tester.view.resetPhysicalSize();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: BookTheme.make(brightness),
          home: Home(light: brightness == Brightness.light, onTheme: (_) {}),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.text('Sua estante começa aqui'), findsOneWidget);
      expect(find.text('Adicionar livros'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => database.close());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('muda a leitura nos detalhes e atualiza o ícone da capa', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final database = (await tester.runAsync(() async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await db.execute(
        'CREATE TABLE books (id TEXT PRIMARY KEY, title TEXT, status TEXT, notes TEXT, physical_page INTEGER)',
      );
      await db.insert('books', {
        'id': '1',
        'title': 'Um livro',
        'status': 'Não iniciado',
        'notes': 'Anotação salva',
        'physical_page': 83,
      });
      return db;
    }))!;
    LibraryDatabase.instance.db = database;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(home: Home(light: false, onTheme: (_) {})),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.tap(find.text('Um livro'));
    await tester.pumpAndSettle();

    final finished = find.descendant(
      of: find.byType(ReadingStatusPicker),
      matching: find.byTooltip('Já li'),
    );
    expect(finished, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(finished);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ReadingStatusPicker>(find.byType(ReadingStatusPicker))
          .selected,
      ReadingStatus.finished,
    );
    expect(find.text('Página 83'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Navigator.of(tester.element(finished)).pop();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byTooltip('Já li'),
        matching: find.byType(CircleAvatar),
      ),
      findsOneWidget,
    );
    final saved = (await tester.runAsync(
      () => database.query('books'),
    ))!.single;
    expect(saved['status'], 'Concluído');
    expect(saved['notes'], 'Anotação salva');
    expect(saved['physical_page'], 83);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(database.close);
  });
}
