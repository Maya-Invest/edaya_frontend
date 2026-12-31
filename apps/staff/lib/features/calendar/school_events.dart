import '../../core/json.dart';

/// What an event is, as the server names it.
enum EventKind {
  holiday('holiday', ('Public holiday', 'Jour férié')),
  vacation('break', ('School holidays', 'Vacances')),
  ceremony('event', ('Event', 'Événement')),
  closure('other', ('Closure', 'Fermeture'));

  const EventKind(this.wire, this.label);
  final String wire;
  final (String, String) label;

  static EventKind of(Object? wire) =>
      values.firstWhere((kind) => kind.wire == wire, orElse: () => closure);
}

/// One event as people see it. An event for several classes is stored once per
/// class, so those records are read and changed together.
class SchoolEvents {
  SchoolEvents(this.records);
  final List<Json> records;

  Json get first => records.first;
  String get id => first.id;
  String get title => first.s('title');
  EventKind get kind => EventKind.of(first['kind']);
  String get from => first.s('startDate').split('T').first;
  String get to => first.s('endDate').split('T').first;
  bool get closed => first.on('isNonSchoolDay');
  bool get wholeSchool => first['scopeKind'] == 'school' || first['scopeId'] == null;
  bool get forLevel => first['scopeKind'] == 'grade_level';
  Set<String> get scopes => {
    if (!wholeSchool)
      for (final row in records) row.s('scopeId'),
  };
  String get hours => [first.opt('startTime'), first.opt('endTime')].nonNulls.join(' – ');

  bool covers(String day) => from.compareTo(day) <= 0 && to.compareTo(day) >= 0;
  bool meets(String start, String end) => from.compareTo(end) <= 0 && to.compareTo(start) >= 0;

  static List<SchoolEvents> group(List<Json> rows) {
    final groups = <Object, List<Json>>{};
    for (final row in rows) {
      final Object key = row['scopeKind'] == 'class_group' && row['scopeId'] != null
          ? (
              row.s('title').trim(),
              row['startDate'],
              row['endDate'],
              row['startTime'],
              row['endTime'],
              row['location'],
              row['kind'],
              row['description'] ?? '',
              row['isNonSchoolDay'],
            )
          : row.id;
      (groups[key] ??= []).add(row);
    }
    return groups.values.map(SchoolEvents.new).toList()..sort((a, b) {
      final day = a.from.compareTo(b.from);
      return day != 0 ? day : b.to.compareTo(a.to);
    });
  }

  /// The records to write and to remove so that the event covers [scopes].
  /// Records already there keep their identity.
  static ({List<Json> save, List<String> remove}) plan({
    required List<Json> before,
    required Json values,
    required String scopeKind,
    required Set<String> scopes,
    required String Function(String? scope) newId,
    required String createdAt,
  }) {
    final targets = <String?>{if (scopeKind == 'school') null else ...scopes};
    final left = [...before];
    final paired = <String?, Json?>{};
    for (final scope in targets) {
      final at = left.indexWhere((row) => row['scopeId'] == scope);
      paired[scope] = at < 0 ? null : left.removeAt(at);
    }
    final save = <Json>[];
    for (final scope in targets) {
      final old = paired[scope] ?? (left.isEmpty ? null : left.removeAt(0));
      final next = <String, dynamic>{
        ...values,
        'id': old?.id ?? newId(scope),
        'scopeKind': scopeKind,
        'scopeId': scope,
        'createdAt': old?['createdAt'] ?? createdAt,
      };
      if (old == null || next.entries.any((e) => old[e.key] != e.value)) save.add(next);
    }
    return (save: save, remove: [for (final row in left) row.id]);
  }
}
