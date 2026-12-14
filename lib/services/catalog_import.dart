import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:sqflite/sqflite.dart';
import '../data/library_database.dart';
import 'storage_service.dart';

String normalize(String value) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  var result = value.trim().toLowerCase();
  for (var i = 0; i < from.length; i++) {
    result = result.replaceAll(from[i], to[i]);
  }
  return result
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

String _cell(Data? cell) => cell?.value?.toString().trim() ?? '';
const _fields = <String, List<String>>{
  'title': [
    'titulo',
    'nome',
    'nome do livro',
    'livro',
    'obra',
    'titulo do livro',
  ],
  'author': ['autor', 'autora', 'autores', 'autor a', 'autor es'],
  'publisher': ['editora', 'publisher'],
  'description': [
    'descricao',
    'sinopse',
    'sinopse detalhada',
    'resumo',
    'observacoes',
    'detalhes',
  ],
  'language': ['idioma', 'lingua'],
  'isbn': ['isbn', 'isbn 13', 'isbn 10'],
  'category': ['tipo', 'tipo de item', 'tipo de obra', 'categoria', 'colecao'],
  'series': ['serie', 'serie ou colecao', 'saga'],
  'volume': ['volume', 'vol'],
  'genre': ['genero', 'genero literario'],
  'publication_year': ['ano', 'ano de publicacao original'],
  'total_pages': ['numero de paginas', 'paginas'],
  'verification': ['status da verificacao'],
  'catalog_number': ['numero'],
  'original_filename': ['nome original do arquivo'],
  'source_research': ['fonte da pesquisa'],
  'source_editorial': ['fonte dos dados editoriais'],
  '_photo': [
    'foto',
    'imagem',
    'capa',
    'arquivo da capa',
    'nome da imagem',
    'nome da imagem renomeada',
    'nome do arquivo',
    'arquivo imagem',
  ],
};

List<Map<String, String>> parseSpreadsheet(String path) {
  final file = File(path);
  if (file.lengthSync() > 30 * 1024 * 1024) {
    throw const FormatException('A planilha excede 30 MB.');
  }
  final excel = Excel.decodeBytes(file.readAsBytesSync());
  for (final sheet in excel.tables.values) {
    final rows = sheet.rows;
    final maxHeader = rows.length < 10 ? rows.length : 10;
    for (var h = 0; h < maxHeader; h++) {
      final columns = <String, int>{};
      for (var c = 0; c < rows[h].length; c++) {
        final header = normalize(_cell(rows[h][c]));
        for (final field in _fields.entries) {
          if (field.value.contains(header)) {
            if (field.key == 'category' && header.startsWith('tipo')) {
              columns[field.key] = c;
            } else {
              columns.putIfAbsent(field.key, () => c);
            }
          }
        }
      }
      if (!columns.containsKey('title')) continue;
      final books = <Map<String, String>>[];
      for (final row in rows.skip(h + 1)) {
        final book = <String, String>{};
        for (final entry in columns.entries) {
          book[entry.key] = entry.value < row.length
              ? _cell(row[entry.value])
              : '';
        }
        if ((book['title'] ?? '').isNotEmpty) books.add(book);
        if (books.length > 10000) {
          throw const FormatException('A planilha excede 10 mil livros.');
        }
      }
      if (books.isEmpty) {
        throw const FormatException(
          'A planilha não contém livros abaixo do cabeçalho.',
        );
      }
      return books;
    }
  }
  throw const FormatException(
    'Nenhuma coluna Título ou Nome do livro foi encontrada nas primeiras linhas da planilha.',
  );
}

String _key(Map<String, Object?> book) => [
  'title',
  'author',
  'series',
  'volume',
].map((k) => normalize(book[k]?.toString() ?? '')).join('|');
String _basename(String text) => text.replaceAll('\\', '/').split('/').last;
final _coverExtension = RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false);
String _imageKey(String name) =>
    normalize(_basename(name).replaceFirst(_coverExtension, ''));
String _photoName(Map<String, String> row) => _basename(row['_photo'] ?? '');
String _publisher(Map<String, Object?> book) =>
    normalize(book['publisher'] as String? ?? '');

String? _category(String value) {
  final v = normalize(value);
  if (v.contains('manga')) return 'Mangás';
  if (v.contains('quadrinho') ||
      v.contains('quadrino') ||
      v == 'hq' ||
      v == 'hqs' ||
      v.contains('comic')) {
    return 'Quadrinhos';
  }
  if (v == 'livro' || v == 'livros') return 'Livros';
  return null;
}

String _editionPhoto(String name) =>
    '${_imageKey(name)}${p.extension(name).toLowerCase()}';

class ImportReport {
  const ImportReport(
    this.added,
    this.duplicates,
    this.covers,
    this.missingPhotos,
  );
  final int added, duplicates, covers;
  final List<String> missingPhotos;
  int get missing => missingPhotos.length;
}

class CatalogImport {
  CatalogImport({this.database, this.rootDirectory});
  final Database? database;
  final Directory? rootDirectory;
  Future<List<Map<String, String>>> preview(String path) =>
      compute(parseSpreadsheet, path);

  Future<ImportReport> save(
    List<Map<String, String>> rows,
    String? zipPath,
  ) async {
    final db = database ?? LibraryDatabase.instance.db;
    final root = rootDirectory ?? await StorageService().root();
    InputFileStream? input;
    final created = <File>[];
    final byName = <String, List<ArchiveFile>>{};
    try {
      if (zipPath != null) {
        if (await File(zipPath).length() > 128 * 1024 * 1024) {
          throw const FormatException('O ZIP excede 128 MB.');
        }
        input = InputFileStream(zipPath);
        final archive = ZipDecoder().decodeStream(input);
        if (archive.files.length > 20000) {
          throw const FormatException('O ZIP contém arquivos demais.');
        }
        for (final entry in archive.files) {
          if (!entry.isFile ||
              entry.isSymbolicLink ||
              !_coverExtension.hasMatch(entry.name) ||
              entry.size > 10 * 1024 * 1024 ||
              entry.size < 0) {
            continue;
          }
          byName.putIfAbsent(_imageKey(entry.name), () => []).add(entry);
        }
      }
      var added = 0, duplicates = 0, covers = 0;
      final missingPhotos = <String>[];
      await db.transaction((txn) async {
        final known = <String, List<Map<String, Object?>>>{};
        final isbns = <String, Map<String, Object?>>{};
        final byCatalogNumber = <String, List<Map<String, Object?>>>{};
        for (final record in await txn.query('books')) {
          final book = Map<String, Object?>.from(record);
          known.putIfAbsent(_key(book), () => []).add(book);
          final isbn = normalize(book['isbn'] as String? ?? '');
          if (isbn.isNotEmpty) isbns[isbn] = book;
          final number = book['catalog_number'] as String? ?? '';
          if (number.isNotEmpty) {
            byCatalogNumber.putIfAbsent(number, () => []).add(book);
          }
        }
        final rowGroups = <String, List<Map<String, String>>>{};
        for (final row in rows) {
          rowGroups.putIfAbsent(_key(row), () => []).add(row);
        }
        final legacyTargets = <Map<String, String>, Map<String, Object?>>{};
        for (final group in rowGroups.entries) {
          for (final book in known[group.key] ?? const []) {
            if ((book['catalog_photo'] as String? ?? '').isNotEmpty) continue;
            final candidates = group.value.where((row) {
              if (legacyTargets.containsKey(row)) return false;
              final publisher = _publisher(row);
              return publisher.isEmpty ||
                  _publisher(book).isEmpty ||
                  publisher == _publisher(book);
            }).toList();
            if (candidates.isEmpty && group.value.length == 1) {
              final only = group.value.single;
              if (!legacyTargets.containsKey(only) &&
                  _photoName(only).isEmpty) {
                legacyTargets[only] = book;
              }
              continue;
            }
            if (candidates.isEmpty) continue;
            // The previous importer kept the last matching row's metadata.
            final target = candidates.lastWhere(
              (row) =>
                  (row['catalog_number'] ?? '').isNotEmpty &&
                  row['catalog_number'] == book['catalog_number'],
              orElse: () => candidates.last,
            );
            legacyTargets[target] = book;
          }
        }

        Future<String?> photoFor(Map<String, String> row, String old) async {
          if (zipPath == null) return null;
          final photo = _photoName(row);
          final expected = photo.isEmpty ? row['title']! : photo;
          List<ArchiveFile>? matchesFor(String name) {
            final options = byName[_imageKey(name)];
            final exact = options
                ?.where(
                  (file) => _editionPhoto(file.name) == _editionPhoto(name),
                )
                .toList();
            return exact?.isNotEmpty == true ? exact : options;
          }

          var matches = photo.isEmpty
              ? byName[normalize(expected)]
              : matchesFor(expected);
          final original = row['original_filename'] ?? '';
          if (matches == null && original.isNotEmpty) {
            matches = matchesFor(original);
          }
          if (matches?.length != 1) {
            missingPhotos.add(expected);
            return null;
          }
          final output = OutputMemoryStream();
          matches!.single.writeContent(output);
          final bytes = output.getBytes();
          if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
            missingPhotos.add(expected);
            return null;
          }
          final oldFile = File(p.join(root.path, old));
          if (old.isNotEmpty &&
              !p.isAbsolute(old) &&
              p.isWithin(root.path, p.normalize(oldFile.path)) &&
              await oldFile.exists() &&
              await sha256.bind(oldFile.openRead()).first ==
                  sha256.convert(bytes)) {
            return null;
          }
          final relative = p.join('Capas', '${const Uuid().v4()}.img');
          final cover = File(p.join(root.path, relative));
          created.add(cover);
          await cover.writeAsBytes(bytes);
          covers++;
          return relative;
        }

        for (final row in rows) {
          final category = _category(row['category'] ?? '');
          final photoName = _photoName(row);
          final candidate = <String, Object?>{
            'id': const Uuid().v4(),
            'title': row['title'] ?? '',
            'author': row['author'] ?? '',
            'publisher': row['publisher'] ?? '',
            'description': row['description'] ?? '',
            'language': row['language'] ?? '',
            'isbn': row['isbn'] ?? '',
            'category': category ?? 'Livros',
            'catalog_photo': photoName,
            'series': row['series'] ?? '',
            'volume': row['volume'] ?? '',
            'genre': row['genre'] ?? '',
            'publication_year': row['publication_year'] ?? '',
            'total_pages': row['total_pages'] ?? '',
            'verification': row['verification'] ?? '',
            'catalog_number': row['catalog_number'] ?? '',
            'original_filename': row['original_filename'] ?? '',
            'source_research': row['source_research'] ?? '',
            'source_editorial': row['source_editorial'] ?? '',
            'source': 'Planilha',
            'added': DateTime.now().toIso8601String(),
          };
          final key = _key(candidate), isbn = normalize(row['isbn'] ?? '');
          final editions = known.putIfAbsent(key, () => []);
          final sameEdition = editions.where((book) {
            final savedPhoto = book['catalog_photo'] as String? ?? '';
            if (photoName.isNotEmpty) {
              return savedPhoto.isNotEmpty &&
                  _editionPhoto(savedPhoto) == _editionPhoto(photoName);
            }
            return _publisher(book) == _publisher(candidate) &&
                (savedPhoto.isEmpty || rowGroups[key]!.length == 1);
          }).toList();
          final byIsbn = isbns[isbn];
          final savedPhoto = byIsbn?['catalog_photo'] as String? ?? '';
          final original = row['original_filename'] ?? '';
          final renamedEdition = original.isEmpty || photoName.isEmpty
              ? const <Map<String, Object?>>[]
              : (byCatalogNumber[row['catalog_number']] ?? []).where((book) {
                  final oldPhoto = book['catalog_photo'] as String? ?? '';
                  return oldPhoto.isNotEmpty &&
                      _editionPhoto(oldPhoto) == _editionPhoto(original) &&
                      normalize(book['author'] as String? ?? '') ==
                          normalize(row['author'] ?? '');
                }).toList();
          final existing =
              (sameEdition.length == 1 ? sameEdition.single : null) ??
              (byIsbn != null &&
                      (savedPhoto.isEmpty ||
                          photoName.isEmpty ||
                          _editionPhoto(savedPhoto) == _editionPhoto(photoName))
                  ? byIsbn
                  : null) ??
              legacyTargets[row] ??
              (renamedEdition.length == 1 ? renamedEdition.single : null);
          if (existing != null) {
            duplicates++;
            final changes = <String, Object?>{};
            for (final field in [
              'title',
              'author',
              'publisher',
              'description',
              'language',
              'isbn',
              'catalog_photo',
              'series',
              'volume',
              'genre',
              'publication_year',
              'total_pages',
              'verification',
              'catalog_number',
              'original_filename',
              'source_research',
              'source_editorial',
            ]) {
              final value = candidate[field] as String;
              if (value.isNotEmpty && existing[field] != value) {
                changes[field] = value;
              }
            }
            if (category != null && existing['category'] != category) {
              changes['category'] = category;
            }
            final photo = await photoFor(
              row,
              existing['cover'] as String? ?? '',
            );
            if (photo != null) changes['cover'] = photo;
            if (changes.isNotEmpty) {
              await txn.update(
                'books',
                changes,
                where: 'id = ?',
                whereArgs: [existing['id']],
              );
              final oldKey = _key(existing);
              final oldIsbn = normalize(existing['isbn'] as String? ?? '');
              existing.addAll(changes);
              final updatedKey = _key(existing);
              if (oldKey != updatedKey) {
                known[oldKey]?.remove(existing);
                known.putIfAbsent(updatedKey, () => []).add(existing);
              }
              if (isbn.isNotEmpty &&
                  oldIsbn != isbn &&
                  isbns[oldIsbn] == existing) {
                isbns.remove(oldIsbn);
              }
              if (isbn.isNotEmpty) isbns[isbn] = existing;
            }
            continue;
          }
          final photo = await photoFor(row, '');
          if (photo != null) candidate['cover'] = photo;
          await txn.insert('books', candidate);
          editions.add(candidate);
          if (isbn.isNotEmpty) isbns[isbn] = candidate;
          added++;
        }
      });
      return ImportReport(
        added,
        duplicates,
        covers,
        List.unmodifiable(missingPhotos),
      );
    } catch (_) {
      for (final file in created) {
        if (await file.exists()) await file.delete();
      }
      rethrow;
    } finally {
      input?.closeSync();
    }
  }
}
