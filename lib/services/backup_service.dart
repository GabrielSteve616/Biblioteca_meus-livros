import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../data/library_database.dart';
import '../utils/validation.dart';
import 'storage_service.dart';

/// Backups are merged only. Incoming paths are never used as destination paths.
class BackupService {
  static const maxBytes = 128 * 1024 * 1024;
  final storage = StorageService();
  final database = LibraryDatabase.instance.db;
  Future<String> hashFile(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();

  Future<bool> export({required bool full}) async {
    final root = await storage.root();
    final temp = await Directory.systemTemp.createTemp('biblioteca_export_');
    try {
      final books = await database.query('books');
      final files = await database.query('files');
      final positions = await database.query('reading_positions');
      final assets = <Map<String, Object?>>[];
      final paths = <String, String>{};
      Future<void> addAsset(String relative) async {
        if (relative.isEmpty || paths.containsKey(relative)) return;
        if (p.isAbsolute(relative) ||
            !p.isWithin(root.path, p.normalize(p.join(root.path, relative)))) {
          throw const FormatException('Caminho local inválido.');
        }
        final file = File(p.join(root.path, relative));
        if (!await file.exists()) {
          throw Exception(
            'Um arquivo da biblioteca não foi encontrado: $relative',
          );
        }
        final id = const Uuid().v4();
        paths[relative] = id;
        assets.add({
          'path': relative,
          'id': id,
          'sha256': await hashFile(file),
          'size': await file.length(),
        });
      }

      if (full) {
        for (final b in books) {
          await addAsset(b['cover'] as String? ?? '');
        }
        for (final f in files) {
          await addAsset(f['relative_path'] as String);
        }
        final size = assets.fold<int>(
          0,
          (sum, item) => sum + (item['size'] as int),
        );
        if (size > maxBytes) {
          throw Exception(
            'Esta versão exporta até 128 MB por backup completo.',
          );
        }
      }
      final manifest = {
        'format': 'biblioteca-pessoal',
        'version': 1,
        'created': DateTime.now().toUtc().toIso8601String(),
        'books': books,
        'files': files,
        'positions': positions,
        'assets': assets,
      };
      final jsonBytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest)),
      );
      Uint8List result;
      if (full) {
        final jsonFile = File(p.join(temp.path, 'biblioteca.json'));
        await jsonFile.writeAsBytes(jsonBytes);
        final zipFile = File(p.join(temp.path, 'backup.zip'));
        final encoder = ZipFileEncoder();
        encoder.create(zipFile.path, level: ZipFileEncoder.store);
        try {
          await encoder.addFile(jsonFile, 'biblioteca.json');
          for (final item in assets) {
            await encoder.addFile(
              File(p.join(root.path, item['path'] as String)),
              'assets/${item['id']}',
            );
          }
        } finally {
          await encoder.close();
        }
        if (await zipFile.length() > maxBytes) {
          throw Exception('O backup ultrapassou 128 MB.');
        }
        result = await zipFile.readAsBytes();
      } else {
        result = jsonBytes;
      }
      final ext = full ? 'zip' : 'json';
      final selected = await FilePicker.platform.saveFile(
        dialogTitle: 'Salvar backup',
        fileName: 'biblioteca.$ext',
        type: FileType.custom,
        allowedExtensions: [ext],
        bytes: result,
      );
      return selected != null;
    } finally {
      await temp.delete(recursive: true);
    }
  }

  Future<String> restore() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip', 'json'],
    );
    if (picked == null) return 'Restauração cancelada.';
    final source = File(picked.files.single.path!);
    if (await source.length() > maxBytes) {
      throw Exception('O backup ultrapassa o limite de 128 MB.');
    }
    final temp = await Directory.systemTemp.createTemp('biblioteca_restore_');
    InputFileStream? input;
    final created = <File>[];
    try {
      final isZip = picked.files.single.extension?.toLowerCase() == 'zip';
      Map<String, ArchiveFile> entries = {};
      String raw;
      if (isZip) {
        input = InputFileStream(source.path);
        final archive = ZipDecoder().decodeStream(input);
        var total = 0;
        for (final entry in archive.files) {
          if (!entry.isFile ||
              entry.isSymbolicLink ||
              !isSafeBackupEntry(entry.name) ||
              entries.containsKey(entry.name)) {
            throw const FormatException(
              'Arquivo ZIP contém caminhos inválidos.',
            );
          }
          total += entry.size;
          if (entry.size < 0 || total > maxBytes + 10 * 1024 * 1024) {
            throw const FormatException(
              'Backup descompactado excede o limite.',
            );
          }
          entries[entry.name] = entry;
        }
        final entry = entries['biblioteca.json'];
        if (entry == null || entry.size > 10 * 1024 * 1024) {
          throw const FormatException('Manifesto ausente ou muito grande.');
        }
        raw = utf8.decode(entry.readBytes()!);
      } else {
        raw = await source.readAsString();
      }
      final data = jsonDecode(raw);
      if (data is! Map ||
          data['format'] != 'biblioteca-pessoal' ||
          data['version'] != 1 ||
          data['books'] is! List ||
          data['files'] is! List ||
          data['assets'] is! List ||
          data['positions'] is! List) {
        throw const FormatException('Formato ou versão do backup inválido.');
      }
      final assetMap = <String, File>{};
      if (isZip) {
        for (final dynamic item in data['assets'] as List) {
          if (item is! Map ||
              item['id'] is! String ||
              item['path'] is! String ||
              item['sha256'] is! String ||
              item['size'] is! int ||
              assetMap.containsKey(item['path'])) {
            throw const FormatException('Referência de arquivo inválida.');
          }
          final id = item['id'] as String;
          if (!RegExp(r'^[0-9a-f-]{36}$').hasMatch(id)) {
            throw const FormatException('Identificador de arquivo inválido.');
          }
          final entry = entries['assets/$id'];
          if (entry == null || entry.size != item['size']) {
            throw const FormatException(
              'Arquivo ausente ou tamanho incorreto.',
            );
          }
          final staged = File(p.join(temp.path, id));
          final out = OutputFileStream(staged.path);
          try {
            entry.writeContent(out);
          } finally {
            out.closeSync();
          }
          if (await staged.length() != item['size'] ||
              await hashFile(staged) != item['sha256']) {
            throw const FormatException('A integridade de um arquivo falhou.');
          }
          assetMap[item['path'] as String] = staged;
        }
      }
      final root = await storage.root();
      var added = 0, skipped = 0, fileCount = 0;
      await database.transaction((txn) async {
        final newIds = <String>{};
        for (final dynamic value in data['books'] as List) {
          if (value is! Map ||
              value['id'] is! String ||
              value['title'] is! String) {
            throw const FormatException('Obra inválida.');
          }
          final book = Map<String, Object?>.from(value);
          final id = book['id'] as String;
          final existing = await txn.query(
            'books',
            where: 'id = ?',
            whereArgs: [id],
          );
          if (existing.isNotEmpty) {
            newIds.add(id);
            final cover = book['cover'] as String? ?? '';
            if ((existing.first['cover'] as String? ?? '').isEmpty &&
                assetMap.containsKey(cover)) {
              final rel = p.join('Capas', '${const Uuid().v4()}.jpg');
              final dest = File(p.join(root.path, rel));
              await assetMap[cover]!.copy(dest.path);
              created.add(dest);
              await txn.update(
                'books',
                {'cover': rel},
                where: 'id = ?',
                whereArgs: [id],
              );
            }
            skipped++;
            continue;
          }
          final cover = book['cover'] as String? ?? '';
          book['cover'] = '';
          if (assetMap.containsKey(cover)) {
            final rel = p.join('Capas', '${const Uuid().v4()}.jpg');
            final dest = File(p.join(root.path, rel));
            await assetMap[cover]!.copy(dest.path);
            created.add(dest);
            book['cover'] = rel;
          }
          await txn.insert('books', book);
          newIds.add(id);
          added++;
        }
        for (final dynamic value in data['files'] as List) {
          if (value is! Map ||
              value['id'] is! String ||
              value['book_id'] is! String ||
              value['relative_path'] is! String ||
              value['hash'] is! String) {
            throw const FormatException('Registro de arquivo inválido.');
          }
          if (!newIds.contains(value['book_id']) ||
              !assetMap.containsKey(value['relative_path'])) {
            continue;
          }
          final staged = assetMap[value['relative_path']]!;
          if (await hashFile(staged) != value['hash']) {
            throw const FormatException(
              'Hash do arquivo não corresponde ao registro.',
            );
          }
          if ((await txn.query(
            'files',
            where: 'hash = ? OR id = ?',
            whereArgs: [value['hash'], value['id']],
          )).isNotEmpty) {
            continue;
          }
          final ext = p
              .extension(value['relative_path'] as String)
              .toLowerCase();
          if (!['.pdf', '.epub', '.cbz'].contains(ext)) {
            throw const FormatException('Formato de arquivo inválido.');
          }
          final rel = p.join(
            'Livros',
            const Uuid().v4(),
            '${const Uuid().v4()}$ext',
          );
          final dest = File(p.join(root.path, rel));
          await dest.parent.create(recursive: true);
          await staged.copy(dest.path);
          created.add(dest);
          await txn.insert('files', {
            'id': value['id'],
            'book_id': value['book_id'],
            'relative_path': rel,
            'hash': value['hash'],
          });
          fileCount++;
        }
        for (final dynamic value in data['positions'] as List) {
          if (value is! Map ||
              value['file_id'] is! String ||
              value['location'] is! String) {
            throw const FormatException('Posição inválida.');
          }
          if ((await txn.query(
            'files',
            where: 'id = ?',
            whereArgs: [value['file_id']],
          )).isNotEmpty) {
            await txn.insert(
              'reading_positions',
              Map<String, Object?>.from(value),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
      return '$added obra(s) restaurada(s), $fileCount arquivo(s), $skipped obra(s) já existente(s).';
    } catch (_) {
      for (final file in created) {
        if (await file.exists()) await file.delete();
      }
      rethrow;
    } finally {
      input?.closeSync();
      await temp.delete(recursive: true);
    }
  }
}
