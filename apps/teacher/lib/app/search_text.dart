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
