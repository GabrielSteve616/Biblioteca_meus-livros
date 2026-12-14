import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/library_database.dart';
import 'reading_status.dart';

class ReadingNotesScreen extends StatefulWidget {
  const ReadingNotesScreen({super.key, required this.book, this.onSave});
  final Map<String, Object?> book;
  final Future<void> Function(Map<String, Object?>)? onSave;
  @override
  State<ReadingNotesScreen> createState() => _ReadingNotesScreenState();
}

class _ReadingNotesScreenState extends State<ReadingNotesScreen> {
  final form = GlobalKey<FormState>();
  late final TextEditingController notes;
  late final TextEditingController page;
  late ReadingStatus status;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    notes = TextEditingController(text: widget.book['notes'] as String? ?? '');
    final current = widget.book['physical_page'] as int? ?? 0;
    page = TextEditingController(text: current > 0 ? '$current' : '');
    status = ReadingStatus.fromValue(widget.book['status']);
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || saving) return;
    setState(() => saving = true);
    try {
      final data = <String, Object?>{
        'status': status.value,
        'notes': notes.text.trim(),
        'physical_page': int.tryParse(page.text.trim()) ?? 0,
      };
      if (widget.onSave != null) {
        await widget.onSave!(data);
      } else {
        await LibraryDatabase.instance.update(
          widget.book['id'] as String,
          data,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Não foi possível salvar: $e')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    notes.dispose();
    page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Minha leitura')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.book['title'] as String,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 20),
          ReadingStatusPicker(
            selected: status,
            onChanged: saving
                ? null
                : (value) => setState(() => status = value),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: page,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(7),
            ],
            decoration: const InputDecoration(
              labelText: 'Página onde parei',
              hintText: 'Ex.: 85',
              helperText: 'Deixe em branco para não marcar uma página.',
              prefixIcon: Icon(Icons.bookmark_border),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isNotEmpty && (int.tryParse(text) ?? 0) < 1) {
                return 'Informe uma página maior que zero.';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: notes,
            minLines: 6,
            maxLines: 15,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Minhas anotações',
              hintText:
                  'Escreva aqui suas ideias, trechos ou o que achou interessante...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: saving ? null : save,
            icon: const Icon(Icons.check),
            label: Text(saving ? 'Salvando...' : 'Salvar leitura'),
          ),
        ],
      ),
    ),
  );
}
