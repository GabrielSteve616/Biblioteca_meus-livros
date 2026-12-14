import 'dart:math' as math;
import 'package:flutter/material.dart';

class BookshelfView extends StatelessWidget {
  const BookshelfView({
    super.key,
    required this.books,
    required this.onBookTap,
    required this.coverBuilder,
  });
  final List<Map<String, Object?>> books;
  final ValueChanged<Map<String, Object?>> onBookTap;
  final Widget Function(Map<String, Object?>) coverBuilder;
  static const spineWidth = 37.0;
  static const colors = [
    Color(0xff324f67),
    Color(0xff67514c),
    Color(0xff4c5b53),
    Color(0xff5b5067),
    Color(0xff655a42),
    Color(0xff3e5960),
  ];
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = math.max(
        1,
        ((constraints.maxWidth - 40) / spineWidth).floor(),
      );
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: (books.length / count).ceil(),
        itemBuilder: (context, row) {
          final group = books.skip(row * count).take(count);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: 182,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xff080d15), Color(0xff182833)],
              ),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xff304650)),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 5,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 11, 8, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: group.map((book) {
                        final title = book['title'] as String? ?? '';
                        final volume = book['volume'] as String? ?? '';
                        final color =
                            colors[title.runes.fold<int>(0, (v, c) => v + c) %
                                colors.length];
                        return SizedBox(
                          key: ValueKey<String>(book['id'] as String),
                          width: spineWidth,
                          height: 148,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: ColoredBox(
                                color: color,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    coverBuilder(book),
                                    Material(
                                      type: MaterialType.transparency,
                                      child: InkWell(
                                        onTap: () => onBookTap(book),
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            border: Border(
                                              left: BorderSide(
                                                color: Colors.white.withValues(
                                                  alpha: .16,
                                                ),
                                                width: 3,
                                              ),
                                              right: const BorderSide(
                                                color: Colors.black26,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                          child: RotatedBox(
                                            quarterTurns: 1,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 5,
                                                  ),
                                              child: Text(
                                                '$title${volume.isEmpty ? '' : ' • $volume'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  shadows: [
                                                    Shadow(
                                                      color: Colors.black,
                                                      blurRadius: 3,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                Container(
                  height: 11,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xff52717b),
                        Color(0xff263a46),
                        Color(0xff101a23),
                      ],
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
