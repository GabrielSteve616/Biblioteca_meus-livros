import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/catalog_import.dart';

class ImportCatalogScreen extends StatefulWidget {
  const ImportCatalogScreen({super.key});
  @override
  State<ImportCatalogScreen> createState() => _ImportCatalogScreenState();
}

class _ImportCatalogScreenState extends State<ImportCatalogScreen> {
  final service = CatalogImport();
  String? sheetName, zipPath, zipName, error;
  List<Map<String, String>>? books;
  bool busy = false;
  Future<void> selectSheet() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );
      if (result == null || result.files.single.path == null) return;
      setState(() {
        busy = true;
        error = null;
        books = null;
        sheetName = result.files.single.name;
      });
      final path = result.files.single.path!;
      final parsed = await service.preview(path);
      if (mounted) {
        setState(() {
          books = parsed;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = 'Não foi possível ler a planilha: $e';
          books = null;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> selectZip() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result == null || result.files.single.path == null) return;
      setState(() {
        zipPath = result.files.single.path;
        zipName = result.files.single.name;
        error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => error = 'Não foi possível selecionar o ZIP: $e');
      }
    }
  }

  Future<void> import() async {
    if (books == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final report = await service.save(books!, zipPath);
      if (!mounted) return;
      final missing = report.missingPhotos.take(5).join('\n');
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Importação concluída'),
          content: SingleChildScrollView(
            child: Text(
              '${report.added} item(ns) adicionado(s).\n'
              '${report.duplicates} cadastro(s) existente(s) verificado(s).\n'
              '${report.covers} capa(s) associada(s) ou atualizada(s).'
              '${report.missing == 0 ? '' : '\n\n${report.missing} capa(s) sem correspondência única.\nComparar com o ZIP selecionado, “$zipName”.\n\n$missing'}'
              '${report.missing > 5 ? '\nE mais ${report.missing - 5}.' : ''}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = 'Não foi possível importar: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Importar coleção')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Sua estante, em um só lugar',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Escolha a planilha da coleção e o ZIP com as fotos. Os arquivos originais não serão alterados.',
        ),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('1. Planilha Excel'),
            subtitle: Text(sheetName ?? 'Escolher arquivo .xlsx ou .xls'),
            trailing: const Icon(Icons.chevron_right),
            enabled: !busy,
            onTap: selectSheet,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('2. ZIP de fotos'),
            subtitle: Text(zipName ?? 'Escolher arquivo .zip'),
            trailing: const Icon(Icons.chevron_right),
            enabled: !busy,
            onTap: selectZip,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Use a coluna “Tipo” com Livro, Quadrinho ou Mangá para preencher os filtros. Identifique as capas na coluna “Nome do arquivo” ou “Foto”.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (books != null) ...[
          const SizedBox(height: 24),
          Text(
            '${books!.length} itens encontrados',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...books!
              .take(5)
              .map(
                (b) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.book_outlined),
                  title: Text(b['title'] ?? ''),
                  subtitle: Text(b['author'] ?? ''),
                ),
              ),
          if (books!.length > 5) Text('E mais ${books!.length - 5}...'),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: busy || books == null ? null : import,
          icon: const Icon(Icons.library_add),
          label: const Text('Adicionar à biblioteca'),
        ),
      ],
    ),
  );
}
