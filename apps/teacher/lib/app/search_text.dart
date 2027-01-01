const _accents = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'ï': 'i',
  'î': 'i',
  'ô': 'o',
  'ö': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'œ': 'oe',
};

/// A name as one types it in a hurry: no capitals, no accents.
String searchText(String name) => name.trim().toLowerCase().replaceAllMapped(
  RegExp('[àâäéèêëïîôöùûüçœ]'),
  (match) => _accents[match[0]]!,
);

/// Orders people as a school's own lists do: by family name, then first name.
/// Without either, by what stands in for the name.
int byFamilyName(Map<Object?, Object?> a, Map<Object?, Object?> b) {
  String key(Map<Object?, Object?> row, String field) =>
      searchText(row[field] as String? ?? '');
  for (final field in const ['lastName', 'firstName', 'id']) {
    final order = key(a, field).compareTo(key(b, field));
    if (order != 0) return order;
  }
  return 0;
}
