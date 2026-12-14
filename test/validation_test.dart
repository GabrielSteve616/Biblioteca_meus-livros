import 'package:flutter_test/flutter_test.dart';
import 'package:biblioteca_livros/utils/validation.dart';

void main() {
  test('páginas de quadrinhos são ordenadas por número', () {
    final pages = ['p10.jpg', 'p2.jpg', 'p1.jpg'];
    pages.sort(comparePageNames);
    expect(pages, ['p1.jpg', 'p2.jpg', 'p10.jpg']);
  });
  test('backup rejeita caminhos absolutos e travessia de diretório', () {
    expect(isSafeBackupEntry('biblioteca.json'), isTrue);
    expect(
      isSafeBackupEntry('assets/12345678-1234-1234-1234-123456789abc'),
      isTrue,
    );
    expect(isSafeBackupEntry('../biblioteca.json'), isFalse);
    expect(isSafeBackupEntry('assets/../../dados'), isFalse);
    expect(isSafeBackupEntry('/biblioteca.json'), isFalse);
    expect(isSafeBackupEntry('assets\\..\\biblioteca.json'), isFalse);
  });
}
