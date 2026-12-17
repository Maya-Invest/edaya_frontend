import 'dart:convert';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/preferences.dart';

/// Only optional column identifiers are stored. Required columns are rendered
/// independently so malformed or older preferences cannot hide the name.
class TablePreferences {
  TablePreferences(Workspace work, String table, this.optional, {this.defaults})
    : key = 'columns-${jsonEncode([work.account.id, work.schoolId, table])}';

  final String key;
  final List<String> optional;
  final Set<String>? defaults;

  Set<String> read() => resolve(preference(key));

  Set<String> resolve(String? stored) {
    if (stored != null) {
      try {
        final value = jsonDecode(stored);
        if (value is List && value.every((key) => key is String)) {
          return optional.where(value.contains).toSet();
        }
      } on FormatException {
        // Use the default columns on invalid local data.
      }
    }
    return defaults?.toSet() ?? optional.toSet();
  }

  void save(Set<String> keys) =>
      remember(key, jsonEncode(optional.where(keys.contains).toList()));
}
