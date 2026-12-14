import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:biblioteca_livros/screens/bookshelf_view.dart';

void main() {
  testWidgets('uma lombada permanece fina quando há espaço vazio', (
    tester,
  ) async {
    Map<String, Object?>? tapped;
    final book = <String, Object?>{
      'id': '1',
      'title': 'Um Livro',
      'volume': '',
    };
    const coverKey = ValueKey('capa na lombada');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: BookshelfView(
              books: [book],
              onBookTap: (b) => tapped = b,
              coverBuilder: (b) {
                expect(b, same(book));
                return const ColoredBox(key: coverKey, color: Colors.blue);
              },
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('1'))).width,
      BookshelfView.spineWidth,
    );
    expect(tester.getSize(find.byKey(coverKey)).width, 35);
    expect(find.text('Um Livro'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('1')));
    expect(tapped?['title'], 'Um Livro');
  });
}
