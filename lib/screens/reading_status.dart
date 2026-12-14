import 'package:flutter/material.dart';

enum ReadingStatus {
  notStarted('Não iniciado', 'Ainda não li', Icons.bookmark_border),
  reading('Lendo', 'Estou lendo', Icons.auto_stories_outlined),
  finished('Concluído', 'Já li', Icons.check_rounded);

  const ReadingStatus(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  static ReadingStatus fromValue(Object? value) =>
      values.where((status) => status.value == value).firstOrNull ?? notStarted;
}

class ReadingStatusPicker extends StatelessWidget {
  const ReadingStatusPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ReadingStatus selected;
  final ValueChanged<ReadingStatus>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final status in ReadingStatus.values)
        IconButton.filledTonal(
          tooltip: status.label,
          isSelected: selected == status,
          icon: Icon(status.icon, size: 20),
          style: IconButton.styleFrom(
            minimumSize: const Size(44, 44),
            shape: const CircleBorder(),
          ),
          onPressed: onChanged == null ? null : () => onChanged!(status),
        ),
    ],
  );
}
