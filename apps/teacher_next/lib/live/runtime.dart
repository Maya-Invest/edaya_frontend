String personInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty);
  if (parts.isEmpty) {
    return '?';
  }
  final letters = parts.map((part) => part[0]).take(2).join();
  return letters.toUpperCase();
}
