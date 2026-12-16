typedef SchoolTerm = ({String label, String start, String end});

/// Calendar dates are civil days. UTC arithmetic keeps DST out of term lengths.
abstract final class SchoolDates {
  static String iso(DateTime d) => d.toIso8601String().substring(0, 10);
  static DateTime? parse(String raw) {
    final day = civil(raw);
    return day != null && day.year >= 1900 && day.year <= 2199 ? day : null;
  }

  static DateTime? civil(String raw) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) return null;
    final day = DateTime.tryParse('${raw}T00:00:00Z');
    return day != null && day.year > 0 && iso(day) == raw ? day : null;
  }

  static String displayDate(String value, String language) =>
      language == 'fr' && parse(value) != null
      ? value.split('-').reversed.join('/')
      : value;

  /// Accept pasted ISO dates in either locale and retain unfinished edits.
  static String input(String raw, String language) {
    final value = raw.trim();
    final isoParts = RegExp(
      r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s].*)?$',
    ).firstMatch(value);
    final local = RegExp(
      r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$',
    ).firstMatch(value);
    if (isoParts == null && local == null) return value;
    final dayFirst =
        local != null && (language == 'fr' || int.parse(local[1]!) > 12);
    final year = isoParts?[1] ?? local![3]!;
    final month = isoParts?[2] ?? local![dayFirst ? 2 : 1]!;
    final day = isoParts?[3] ?? local![dayFirst ? 1 : 2]!;
    final result = '$year-${month.padLeft(2, '0')}-${day.padLeft(2, '0')}';
    return parse(result) == null ? value : result;
  }

  static int count(String type) => type == 'semester' ? 2 : 3;

  static List<SchoolTerm> template(
    String type,
    String start,
    String end, {
    DateTime? Function(String) parseDay = parse,
  }) {
    final n = count(type);
    final first = parseDay(start);
    final last = parseDay(end);
    final days = first == null || last == null
        ? 0
        : last.difference(first).inDays + 1;
    final aYear = start.split('-').first;
    final bYear = end.split('-').first;
    final preferred = n == 3
        ? [
            (start, '$aYear-12-19'),
            ('$bYear-01-05', '$bYear-04-03'),
            ('$bYear-04-20', end),
          ]
        : [(start, '$bYear-01-31'), ('$bYear-02-01', end)];
    final fits =
        days >= n &&
        preferred.indexed.every((entry) {
          final (i, (a, b)) = entry;
          return a.compareTo(start) >= 0 &&
              b.compareTo(end) <= 0 &&
              a.compareTo(b) <= 0 &&
              (i == 0 || preferred[i - 1].$2.compareTo(a) < 0);
        });
    String dateAt(int offset) => iso(first!.add(Duration(days: offset)));
    return List.generate(n, (i) {
      final (a, b) = days < n
          ? ('', '')
          : fits
          ? preferred[i]
          : (dateAt(i * days ~/ n), dateAt((i + 1) * days ~/ n - 1));
      return (
        label: n == 3 ? 'Trimestre ${i + 1}' : 'Semestre ${i + 1}',
        start: a,
        end: b,
      );
    });
  }

  static bool ordered(String a, String b) =>
      parse(a) != null && parse(b) != null && a.compareTo(b) <= 0;
}
