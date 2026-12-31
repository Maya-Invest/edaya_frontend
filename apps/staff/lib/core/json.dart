typedef Json = Map<String, dynamic>;

List<Json> rows(Object? value) =>
    value is List ? [for (final row in value) Map<String, dynamic>.from(row as Map)] : [];

/// Field access that treats a missing value the way the pages show it.
extension JsonFields on Json {
  String s(String key) => this[key]?.toString() ?? '';

  /// Null when the field is missing or blank.
  String? opt(String key) {
    final value = s(key).trim();
    return value.isEmpty ? null : value;
  }

  num? n(String key) => switch (this[key]) {
    final num value => value,
    final String value => num.tryParse(value),
    _ => null,
  };
  int i(String key) => n(key)?.toInt() ?? 0;
  bool on(String key) => this[key] == true;
  Json obj(String key) => this[key] is Map ? Map<String, dynamic>.from(this[key] as Map) : const {};
  List<Json> list(String key) => rows(this[key]);
  List<String> strings(String key) =>
      this[key] is List ? [for (final v in this[key] as List) '$v'] : [];

  String get id => s('id');

  /// The calendar day of a date field, whatever time travels with it.
  String day(String key) => s(key).split('T').first;

  /// A day from a form as the server stores calendar dates.
  String? midnight(String key) {
    final value = opt(key);
    return value == null ? null : '${value.split('T').first}T00:00:00.000Z';
  }

  DateTime? at(String key) => DateTime.tryParse(s(key));
}

/// "Yao Koffi". Records without a split name keep their single one.
String personName(Json row) {
  final split = [
    row['lastName'],
    row['firstName'],
  ].whereType<String>().map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');
  return split.isNotEmpty ? split : row.opt('name') ?? row.opt('sourceFullName') ?? '';
}

String? lifeCycle(Json row) =>
    row.opt('status') ??
    switch (row['isActive']) {
      true => 'active',
      false => 'inactive',
      _ => null,
    };

/// Accent- and case-insensitive text, for filtering lists already loaded.
String plain(String value) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ’';
  const to = "aaaaaaceeeeiiiinooooouuuuyyoa'";
  final buffer = StringBuffer();
  for (final char in value.toLowerCase().split('')) {
    final at = from.indexOf(char);
    buffer.write(at < 0 ? char : to[at]);
  }
  return buffer.toString();
}

bool matches(String query, Iterable<Object?> fields) {
  final words = plain(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final text = plain(fields.whereType<Object>().join(' '));
  return words.every(text.contains);
}
