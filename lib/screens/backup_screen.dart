import 'package:flutter/material.dart';
import '../services/backup_service.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final service = BackupService();
  bool busy = false;
  Future<void> run(Future<String> Function() operation) async {
    setState(() => busy = true);
    try {
      final result = await operation();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Operação não concluída: $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backup e Restauração')),
    body: ListView(
      children: [
        if (busy) const LinearProgressIndicator(),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'O backup JSON contém somente metadados. O ZIP inclui arquivos e capas, limitado a 128 MB nesta versão. A restauração mescla obras novas sem apagar as existentes.',
          ),
        ),
        ListTile(
          enabled: !busy,
          leading: const Icon(Icons.description_outlined),
          title: const Text('Exportar JSON'),
          onTap: () => run(
            () async => await service.export(full: false)
                ? 'Backup JSON salvo.'
                : 'Exportação cancelada.',
          ),
        ),
        ListTile(
          enabled: !busy,
          leading: const Icon(Icons.archive_outlined),
          title: const Text('Exportar backup completo'),
          onTap: () => run(
            () async => await service.export(full: true)
                ? 'Backup completo salvo.'
                : 'Exportação cancelada.',
          ),
        ),
        ListTile(
          enabled: !busy,
          leading: const Icon(Icons.restore),
          title: const Text('Restaurar backup'),
          onTap: () => run(service.restore),
        ),
      ],
    ),
  );
}
