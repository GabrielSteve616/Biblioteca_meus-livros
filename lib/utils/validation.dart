/// Compare page names naturally so page 2 is before page 10.
int comparePageNames(String a, String b) {
  final tokens = RegExp(r'\d+|\D+');
  final left = tokens
      .allMatches(a.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  final right = tokens
      .allMatches(b.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = int.tryParse(left[i]);
    final y = int.tryParse(right[i]);
    final result = x != null && y != null
        ? x.compareTo(y)
        : left[i].compareTo(right[i]);
    if (result != 0) return result;
  }
  return left.length.compareTo(right.length);
}

bool isSafeBackupEntry(String name) =>
    RegExp(r'^(biblioteca\.json|assets/[0-9a-f-]{36})$').hasMatch(name);
