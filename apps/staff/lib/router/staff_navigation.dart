import 'workspace_navigation.dart';

/// Only user-visible changes of depth belong here. Filters, typing, tab
/// switches and canonical redirects must not replay an entrance.
class StaffNavigation {
  StaffNavigation(this.uri) : id = WorkspaceNavigation.resolve(uri)?.id;
  final Uri uri;
  final String? id;
  Map<String, String> get query => uri.queryParameters;
  String? get modal => query['modal'];
  bool get task =>
      const {'R005', 'R031', 'R070', 'R071'}.contains(id) ||
      query['task'] == 'grade-entry' ||
      query['task'] == 'attendance-roll-call' ||
      const {'attendance-roll-call', 'create-roll-call'}.contains(modal);
  bool get assistant =>
      id == 'R069' &&
      const {'import', 'generate-timetable'}.contains(query['task'] ?? modal);
  bool get form =>
      modal != null && modal != 'placement-history' ||
      id == 'R085' && query['action'] != null ||
      query['unlink'] != null;
  bool get inspecting =>
      inspections.contains(id) ||
      id == 'R085' && query['correction'] != null ||
      id == 'R131' && query['case'] != null;
  bool get secondary =>
      inspecting ||
      task ||
      assistant ||
      form ||
      id == WorkspaceNavigation.schoolOwnership.id ||
      uri.path == '/support' ||
      uri.path == '/account/security';

  static const inspections = {
    'R001D',
    'R008',
    'R009',
    'R012',
    'R015',
    'R016',
    'R017',
    'R018',
    'R019',
    'R020',
    'R021',
    'R022',
    'R026',
    'R027',
    'R028',
    'R032',
    'R033',
    'R040D',
    'R042',
    'R051D',
    'R059',
    'R060',
    'R066',
    'R075',
    'R076',
    'R077',
    'R079',
    'R083D',
    'R086D',
    'R089',
    'R090',
    'R091',
    'R092',
    'R094',
    'R096D',
    'R100',
    'R101',
    'R104',
    'R105',
    'R106',
    'R107',
    'R108',
    'R109',
    'R110',
    'R111',
    'R115',
    'R116',
    'R117',
    'R118',
    'R119',
    'R120',
    'R121',
  };
  bool dismissesTo(StaffNavigation next) =>
      query.containsKey('unlink') &&
          !next.query.containsKey('unlink') &&
          uri.path == next.uri.path ||
      (form && !next.form ||
              modal == 'placement-history' && next.modal == null) &&
          uri.path == next.uri.path ||
      assistant && !next.assistant && id == next.id ||
      task &&
          !next.task &&
          !next.form &&
          WorkspaceNavigation.resolve(uri)?.link ==
              WorkspaceNavigation.resolve(next.uri)?.link ||
      inspecting &&
          !next.inspecting &&
          !next.form &&
          !next.task &&
          (uri.path.startsWith('${next.uri.path}/') ||
              uri.path == next.uri.path) ||
      id == 'R131' && next.id == 'R072';
}

/// A transient trail scoped to the current workspace. Browser entries store
/// only a sequence number. A reload or a foreign entry starts a new trail.
class StaffTrail {
  final _entries = <({int key, Uri uri})>[];
  int _cursor = -1;
  int _serial = 0;
  Object? _scope;
  void scope(Object? work) {
    if (identical(work, _scope)) return;
    _scope = work;
    _entries.clear();
    _cursor = -1;
  }

  int record(Uri uri, {required bool replace, int? current}) {
    _cursor = _entries.indexWhere((e) => e.key == current);
    if (_cursor < 0) _entries.clear();
    if (replace && _cursor >= 0) {
      _entries[_cursor] = (key: current!, uri: uri);
      return current;
    }
    _entries.length = _cursor + 1;
    if (_entries.length >= 80) _entries.removeAt(0);
    _entries.add((key: ++_serial, uri: uri));
    _cursor = _entries.length - 1;
    return _serial;
  }

  int? distance(int? current, Uri from, Uri target) {
    final index = _entries.indexWhere((e) => e.key == current);
    if (index < 1 || _entries[index].uri != from || from == target) return null;
    for (var i = index - 1; i >= 0; i--) {
      final item = _entries[i].uri;
      if (sameAddress(item, target)) return index - i;
      if (!StaffNavigation(item).secondary) break;
    }
    return null;
  }
}

bool sameAddress(Uri a, Uri b) {
  if (a.path != b.path ||
      a.fragment != b.fragment ||
      a.queryParametersAll.length != b.queryParametersAll.length) {
    return false;
  }
  for (final field in a.queryParametersAll.entries) {
    final other = b.queryParametersAll[field.key];
    if (other == null || other.length != field.value.length) return false;
    for (var i = 0; i < other.length; i++) {
      if (other[i] != field.value[i]) return false;
    }
  }
  return true;
}
