import 'package:flutter/widgets.dart' show StringCharacters;

/// Keep whole graphemes when suggesting a name. Rust validates the submitted
/// value and applies canonical Unicode normalization before persistence.
String suggestShortName(String name) => name
    .trim()
    .replaceAll(RegExp(r'[\p{Zs}\t]+', unicode: true), ' ')
    .characters
    .take(32)
    .toString()
    .trim();
