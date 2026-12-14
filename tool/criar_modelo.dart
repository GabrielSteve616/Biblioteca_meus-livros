import 'dart:io';
import 'package:excel_plus/excel_plus.dart';

void main() {
  final excel = Excel.createExcel();
  final sheet = excel['Sheet1'];
  sheet.appendRow(
    [
      'Título',
      'Autor',
      'Editora',
      'Descrição',
      'Tipo',
      'Série',
      'Volume',
      'ISBN',
      'Idioma',
      'Foto',
    ].map(TextCellValue.new).toList(),
  );
  sheet.setDataValidation(
    CellIndex.indexByString('E2'),
    DataValidation.list(['Livro', 'Quadrinho', 'Mangá']),
    end: CellIndex.indexByString('E10001'),
  );
  File('modelo_colecao.xlsx').writeAsBytesSync(excel.encode()!);
}
