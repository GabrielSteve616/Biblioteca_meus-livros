import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'data/library_database.dart';
import 'theme/book_theme.dart';
import 'screens/backup_screen.dart';
import 'screens/bookshelf_view.dart';
import 'screens/import_catalog_screen.dart';
import 'screens/reading_notes_screen.dart';
import 'screens/reading_status.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LibraryDatabase.instance.open();
  await StorageService().root();
  runApp(const LibraryApp());
}

class LibraryApp extends StatefulWidget {
  const LibraryApp({super.key});
  @override
  State<LibraryApp> createState() => _LibraryAppState();
}

class _LibraryAppState extends State<LibraryApp> {
  bool light = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => light = p.getBool('light') ?? false);
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Minha Biblioteca',
    theme: BookTheme.make(Brightness.light),
    darkTheme: BookTheme.make(Brightness.dark),
    themeMode: light ? ThemeMode.light : ThemeMode.dark,
    home: Home(
      light: light,
      onTheme: (value) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('light', value);
        if (mounted) setState(() => light = value);
      },
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.light, required this.onTheme});
  final bool light;
  final ValueChanged<bool> onTheme;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final db = LibraryDatabase.instance;
  final storage = StorageService();
  List<Map<String, Object?>> books = [];
  String query = '', filter = 'Todos';
  int tab = 0, columns = 3;
  bool shelf = false;
  @override
  void initState() {
    super.initState();
    refresh();
    SharedPreferences.getInstance().then((v) {
      if (mounted) {
        setState(() {
          shelf = v.getBool('shelf') ?? false;
          columns = v.getInt('columns') ?? 3;
        });
      }
    });
  }

  Future<void> refresh() async {
    final value = await db.all();
    if (mounted) setState(() => books = value);
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> edit([Map<String, Object?>? book]) async {
    final title = TextEditingController(text: book?['title'] as String? ?? '');
    final author = TextEditingController(
      text: book?['author'] as String? ?? '',
    );
    final publisher = TextEditingController(
      text: book?['publisher'] as String? ?? '',
    );
    final description = TextEditingController(
      text: book?['description'] as String? ?? '',
    );
    final series = TextEditingController(
      text: book?['series'] as String? ?? '',
    );
    final volume = TextEditingController(
      text: book?['volume'] as String? ?? '',
    );
    final genre = TextEditingController(text: book?['genre'] as String? ?? '');
    final year = TextEditingController(
      text: book?['publication_year'] as String? ?? '',
    );
    final totalPages = TextEditingController(
      text: book?['total_pages'] as String? ?? '',
    );
    final language = TextEditingController(
      text: book?['language'] as String? ?? '',
    );
    var category = book?['category'] as String? ?? 'Livros';
    if (!['Livros', 'Mangás', 'Quadrinhos'].contains(category)) {
      category = 'Livros';
    }
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(book == null ? 'Adicionar livro' : 'Editar informações'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Título *'),
                ),
                TextField(
                  controller: author,
                  decoration: const InputDecoration(labelText: 'Autor'),
                ),
                TextField(
                  controller: publisher,
                  decoration: const InputDecoration(labelText: 'Editora'),
                ),
                TextField(
                  controller: description,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                TextField(
                  controller: genre,
                  decoration: const InputDecoration(
                    labelText: 'Gênero literário',
                  ),
                ),
                TextField(
                  controller: year,
                  decoration: const InputDecoration(
                    labelText: 'Ano de publicação original',
                  ),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: totalPages,
                  decoration: const InputDecoration(
                    labelText: 'Número de páginas',
                  ),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: language,
                  decoration: const InputDecoration(labelText: 'Idioma'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: ['Livros', 'Mangás', 'Quadrinhos']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => update(() => category = v!),
                ),
                TextField(
                  controller: series,
                  decoration: const InputDecoration(labelText: 'Série'),
                ),
                TextField(
                  controller: volume,
                  decoration: const InputDecoration(labelText: 'Volume'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isNotEmpty) {
                  Navigator.pop(ctx, {
                    'title': title.text.trim(),
                    'author': author.text.trim(),
                    'publisher': publisher.text.trim(),
                    'description': description.text.trim(),
                    'category': category,
                    'series': series.text.trim(),
                    'volume': volume.text.trim(),
                    'genre': genre.text.trim(),
                    'publication_year': year.text.trim(),
                    'total_pages': totalPages.text.trim(),
                    'language': language.text.trim(),
                  });
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (data == null) return;
    try {
      if (book == null) {
        await db.save(data);
      } else {
        await db.update(book['id'] as String, data);
      }
      await refresh();
      message('Livro salvo.');
    } catch (e) {
      message('Não foi possível salvar: $e');
    }
  }

  Future<void> setCover(Map<String, Object?> book) async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      final selected = result?.files.single;
      if (selected?.path == null) return;
      if (await File(selected!.path!).length() > 10 * 1024 * 1024) {
        throw Exception('A foto deve ter até 10 MB.');
      }
      final root = await storage.root();
      final relative = p.join('Capas', '${const Uuid().v4()}.img');
      final dest = File(p.join(root.path, relative));
      await File(selected.path!).copy(dest.path);
      try {
        await db.update(book['id'] as String, {'cover': relative});
      } catch (_) {
        await dest.delete();
        rethrow;
      }
      await refresh();
      message('Foto atualizada.');
    } catch (e) {
      message('Não foi possível adicionar a foto: $e');
    }
  }

  Future<void> details(Map<String, Object?> item) async {
    var book = item;
    while (mounted) {
      Future<void>? statusUpdate;
      Future<void> saveStatus(ReadingStatus status) async {
        try {
          await db.update(book['id'] as String, {'status': status.value});
          book = {...book, 'status': status.value};
          await refresh();
        } catch (e) {
          message('Não foi possível atualizar a situação de leitura: $e');
        }
      }

      if (!mounted) return;
      final action = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 90, height: 132, child: cover(book)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book['title'] as String,
                              style: Theme.of(ctx).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              (book['author'] as String?)?.isNotEmpty == true
                                  ? book['author'] as String
                                  : 'Autor não informado',
                            ),
                            const SizedBox(height: 6),
                            Text(book['category'] as String? ?? 'Livros'),
                            const SizedBox(height: 8),
                            StatefulBuilder(
                              builder: (statusContext, setPickerState) {
                                final selected = ReadingStatus.fromValue(
                                  book['status'],
                                );
                                return ReadingStatusPicker(
                                  selected: selected,
                                  onChanged: statusUpdate != null
                                      ? null
                                      : (status) async {
                                          if (status == selected) return;
                                          setPickerState(() {
                                            statusUpdate = saveStatus(status);
                                          });
                                          await statusUpdate;
                                          statusUpdate = null;
                                          if (statusContext.mounted) {
                                            setPickerState(() {});
                                          }
                                        },
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if ((book['publisher'] as String? ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text('Editora: ${book['publisher']}'),
                    ),
                  if ((book['series'] as String? ?? '').isNotEmpty)
                    Text('Série: ${book['series']}  ${book['volume']}'),
                  if ((book['genre'] as String? ?? '').isNotEmpty)
                    Text('Gênero: ${book['genre']}'),
                  if ((book['publication_year'] as String? ?? '').isNotEmpty)
                    Text('Ano original: ${book['publication_year']}'),
                  if ((book['total_pages'] as String? ?? '').isNotEmpty)
                    Text('Número de páginas: ${book['total_pages']}'),
                  if ((book['language'] as String? ?? '').isNotEmpty)
                    Text('Idioma: ${book['language']}'),
                  if ((book['catalog_number'] as String? ?? '').isNotEmpty)
                    Text('Número no catálogo: ${book['catalog_number']}'),
                  if ((book['description'] as String? ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(book['description'] as String),
                    ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_outline),
                    title: const Text('Minha leitura e anotações'),
                    subtitle: (book['physical_page'] as int? ?? 0) > 0
                        ? Text('Página ${book['physical_page']}')
                        : null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, 'reading'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_outlined),
                    title: const Text('Alterar foto'),
                    onTap: () => Navigator.pop(ctx, 'photo'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Editar informações'),
                    onTap: () => Navigator.pop(ctx, 'edit'),
                  ),
                  ListTile(
                    leading: Icon(
                      book['favorite'] == 1
                          ? Icons.favorite
                          : Icons.favorite_border,
                    ),
                    title: Text(
                      book['favorite'] == 1
                          ? 'Remover dos favoritos'
                          : 'Adicionar aos favoritos',
                    ),
                    onTap: () => Navigator.pop(ctx, 'favorite'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('Remover da biblioteca'),
                    onTap: () => Navigator.pop(ctx, 'delete'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await statusUpdate;
      if (action == null || !mounted) return;
      if (action == 'reading') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ReadingNotesScreen(book: book)),
        );
      }
      if (action == 'photo') {
        await setCover(book);
      }
      if (action == 'edit') {
        await edit(book);
      }
      if (action == 'favorite') {
        await db.update(book['id'] as String, {
          'favorite': book['favorite'] == 1 ? 0 : 1,
        });
      }
      if (action == 'delete') {
        if (!mounted) return;
        final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Remover este livro?'),
            content: const Text('O cadastro será removido da biblioteca.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Remover'),
              ),
            ],
          ),
        );
        if (yes == true) {
          await db.delete(book['id'] as String);
          await refresh();
          return;
        }
      }
      await refresh();
      final found = books.where((b) => b['id'] == book['id']);
      if (found.isEmpty) return;
      book = found.first;
    }
  }

  Widget coverImage(
    Map<String, Object?> book, {
    Alignment alignment = Alignment.center,
    Color? tint,
    Widget placeholder = const SizedBox.expand(),
  }) {
    final path = book['cover'] as String? ?? '';
    if (path.isEmpty) return placeholder;
    return FutureBuilder<String>(
      key: ValueKey(path),
      future: storage.absolute(path),
      builder: (ctx, snapshot) => snapshot.hasData
          ? Image.file(
              File(snapshot.data!),
              fit: BoxFit.cover,
              alignment: alignment,
              cacheWidth: 400,
              color: tint,
              colorBlendMode: BlendMode.srcATop,
              errorBuilder: (_, error, stack) => placeholder,
            )
          : placeholder,
    );
  }

  Widget cover(Map<String, Object?> book) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: coverImage(
          book,
          placeholder: const Center(
            child: Icon(Icons.menu_book_outlined, size: 34),
          ),
        ),
      ),
    );
  }

  Widget library() {
    final statusFilter = ReadingStatus.values
        .where((status) => status.value == filter)
        .firstOrNull;
    final visible = books.where((b) {
      if (!'${b['title']} ${b['author']} ${b['series']}'.toLowerCase().contains(
        query.toLowerCase(),
      )) {
        return false;
      }
      if (tab == 2 && b['favorite'] != 1) return false;
      if (statusFilter != null) {
        return ReadingStatus.fromValue(b['status']) == statusFilter;
      }
      return filter == 'Todos' || b['category'] == filter;
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: .24),
                  ),
                ),
                child: Icon(
                  Icons.auto_stories_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tab == 2 ? 'SEUS FAVORITOS' : 'SEU ACERVO',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tab == 2 ? 'Livros especiais' : 'Sua estante pessoal',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${visible.length}',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 5),
              Text(
                visible.length == 1 ? 'livro' : 'livros',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (value) => setState(() => query = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Pesquisar na minha coleção',
              filled: true,
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final category in [
                'Todos',
                'Livros',
                'Mangás',
                'Quadrinhos',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: filter == category,
                    onSelected: (_) => setState(() => filter = category),
                  ),
                ),
              for (final status in ReadingStatus.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Tooltip(
                    message: status.label,
                    child: ChoiceChip(
                      label: Icon(status.icon, size: 20),
                      labelPadding: EdgeInsets.zero,
                      showCheckmark: false,
                      shape: const CircleBorder(),
                      selected: filter == status.value,
                      onSelected: (_) => setState(() => filter = status.value),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_stories_outlined,
                          size: 46,
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: .7),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          books.isEmpty
                              ? 'Sua estante começa aqui'
                              : 'Nenhum livro encontrado',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          books.isEmpty
                              ? 'Importe sua planilha e fotos para montar sua coleção.'
                              : 'Experimente outra busca ou filtro.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (books.isEmpty) ...[
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => setState(() => tab = 1),
                            icon: const Icon(Icons.add),
                            label: const Text('Adicionar livros'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : shelf
              ? BookshelfView(
                  books: visible,
                  onBookTap: details,
                  coverBuilder: (book) => coverImage(
                    book,
                    alignment: const Alignment(-.2, 0),
                    tint: const Color(0x92081019),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visible.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    childAspectRatio: .56,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                  ),
                  itemBuilder: (ctx, i) {
                    final b = visible[i];
                    final status = ReadingStatus.fromValue(b['status']);
                    return InkWell(
                      onTap: () => details(b),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SizedBox(
                              width: double.infinity,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 8,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: cover(b),
                                  ),
                                  if (b['favorite'] == 1)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xcc111b29),
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.favorite,
                                          size: 14,
                                          color: Color(0xffed78ba),
                                        ),
                                      ),
                                    ),
                                  if (status != ReadingStatus.notStarted)
                                    Positioned(
                                      bottom: 6,
                                      left: 6,
                                      child: Tooltip(
                                        message: status.label,
                                        child: CircleAvatar(
                                          radius: 13,
                                          backgroundColor: const Color(
                                            0xee111b29,
                                          ),
                                          foregroundColor: const Color(
                                            0xff8be8df,
                                          ),
                                          child: Icon(status.icon, size: 16),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            b['title'] as String,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            b['author'] as String? ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> importCatalog() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ImportCatalogScreen()),
    );
    if (changed == true) {
      await refresh();
      if (mounted) setState(() => tab = 0);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        ['Minha Biblioteca', 'Adicionar', 'Favoritos', 'Configurações'][tab],
      ),
      actions: [
        if (tab == 0 || tab == 2)
          IconButton(
            tooltip: shelf ? 'Ver capas' : 'Ver estante',
            icon: Icon(shelf ? Icons.grid_view : Icons.view_week_outlined),
            onPressed: () async {
              setState(() => shelf = !shelf);
              (await SharedPreferences.getInstance()).setBool('shelf', shelf);
            },
          ),
      ],
    ),
    body: LibraryBackdrop(
      child: switch (tab) {
        0 || 2 => library(),
        1 => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Monte sua coleção',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Organize os livros que você tem na sua estante física.',
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Importar planilha e fotos'),
                subtitle: const Text('Excel e ZIP de imagens'),
                trailing: const Icon(Icons.chevron_right),
                onTap: importCatalog,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.add_box_outlined),
                title: const Text('Cadastrar livro manualmente'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => edit(),
              ),
            ),
          ],
        ),
        _ => ListView(
          children: [
            SwitchListTile(
              title: const Text('Tema claro'),
              value: widget.light,
              onChanged: widget.onTheme,
            ),
            ListTile(
              title: const Text('Colunas de capas'),
              trailing: DropdownButton<int>(
                value: columns,
                items: [2, 3, 4]
                    .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                    .toList(),
                onChanged: (v) async {
                  if (v == null) return;
                  setState(() => columns = v);
                  (await SharedPreferences.getInstance()).setInt('columns', v);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Backup e Restauração'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BackupScreen()),
              ),
            ),
            const ListTile(
              title: Text('Minha Biblioteca'),
              subtitle: Text('Sua coleção física, sem internet.'),
            ),
          ],
        ),
      },
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.collections_bookmark_outlined),
          label: 'Biblioteca',
        ),
        NavigationDestination(
          icon: Icon(Icons.add_circle_outline),
          label: 'Adicionar',
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border),
          label: 'Favoritos',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          label: 'Configurações',
        ),
      ],
    ),
  );
}
