import 'package:flutter/foundation.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'errors.dart';
import 'json.dart';
import 'nav.dart';
import 'session.dart';

class ListPage {
  const ListPage(this.items, {this.offset = 0, this.total, this.more = false, this.extra});

  /// A whole list that is already loaded, narrowed to what [query] asks for.
  factory ListPage.all(
    List<Json> rows,
    ListQuery query, {
    Iterable<Object?> Function(Json row)? search,
    bool Function(Json row)? where,
    Object? extra,
  }) {
    final kept = [
      for (final row in rows)
        if ((where?.call(row) ?? true) &&
            (query.text.isEmpty || search == null || matches(query.text, search(row))))
          row,
    ];
    return ListPage(kept, total: kept.length, extra: extra);
  }

  final List<Json> items;
  final int offset;
  final int? total;
  final bool more;

  /// Anything else the same read brought, such as totals or facets.
  final Object? extra;
}

const pageSize = 50;

/// What the address asks a list to show.
class ListQuery {
  const ListQuery(this.values);
  final Map<String, String> values;

  String get text => values['q'] ?? '';
  String? operator [](String key) => values[key];
  int get offset => int.tryParse(values['offset'] ?? '')?.clamp(0, 1 << 30) ?? 0;
  String? get sort => values['sort'];
  bool get descending => values['dir'] == 'desc';
}

typedef ListLoad = Future<ListPage> Function(ListQuery query);

/// A list whose filters, page, open record, tab and action live in the
/// address. The record's id follows the list's own path when [byPath].
class Bench extends LevitController with LevitTasksMixin {
  Bench(
    this.session,
    this.nav, {
    required this.base,
    required this.load,
    this.topics = const [],
    this.byPath = false,
    this.defaults = const {},
  });

  final Session session;
  final Nav nav;
  final String base;
  final ListLoad load;
  final List<String> topics;
  final bool byPath;

  /// Filters that apply until the person chooses otherwise.
  final Map<String, String> defaults;

  static const _place = {'id', 'do', 'on', 'peek', 'back', 'tab', 'term'};

  /// The last address inside this list. A page that is leaving never reloads
  /// with another page's filters.
  Uri _last = Uri();
  late final _address = lxComputed<Uri>(() {
    final uri = nav.location;
    if (uri.path == base || uri.path.startsWith('$base/')) _last = uri;
    return _last;
  }, isSensitive: true);

  List<String> get _tail {
    final path = _address().path;
    return path.length <= base.length
        ? const []
        : Uri.parse(path.substring(base.length)).pathSegments.where((s) => s.isNotEmpty).toList();
  }

  Map<String, String> get query => _address().queryParameters;

  late final filters = lxComputed<Map<String, String>>(
    () => {
      ...defaults,
      for (final e in query.entries)
        if (!_place.contains(e.key)) e.key: e.value,
    },
    equals: mapEquals,
    isSensitive: true,
  );

  late final page = own(
    lxAsyncComputed<ListPage>(
      () {
        session.watch(topics);
        return load(ListQuery(filters()));
      },
      emitWaitingOnRecompute: true,
      isSensitive: true,
    ),
  );

  String? get selectedId => byPath ? _tail.firstOrNull : query['id'];
  String get tab => (byPath ? _tail.elementAtOrNull(1) : query['tab']) ?? '';

  Json? get selected {
    final id = selectedId;
    return page().lastValue?.items.where((row) => row.id == id).firstOrNull;
  }

  /// What the panel is doing: `new`, `edit`, `remove`…
  String? get action => query['do'];

  /// What the action applies to inside the record, when it is not the record.
  String? get subject => query['on'];

  String filter(String key) => filters()[key] ?? '';
  String? filterOrNull(String key) => filters()[key];
  bool get filtered => filters().entries.any(
    (e) =>
        !const {'offset', 'sort', 'dir', 'view', 'periodId', 'week'}.contains(e.key) &&
        defaults[e.key] != e.value,
  );

  Map<String, String> get _kept => {
    for (final e in _address.value.queryParameters.entries)
      if (!_place.contains(e.key)) e.key: e.value,
  };

  void _go({String? id, String? tab, Map<String, String?> query = const {}}) {
    final path = !byPath || id == null
        ? base
        : [base, Uri.encodeComponent(id), if (tab != null && tab.isNotEmpty) tab].join('/');
    nav.open(path, {
      ..._kept,
      // Going through several records keeps the term being read.
      if (id != null) 'term': _address.value.queryParameters['term'],
      if (!byPath) 'id': id,
      if (!byPath) 'tab': tab,
      ...query,
    });
  }

  /// The term read inside the open record.
  String? get term => query['term'];
  void setTerm(String? value) => nav.set({'term': value});

  String _currentTab() => byPath
      ? Uri.parse(
              _address.value.path.substring(base.length),
            ).pathSegments.where((s) => s.isNotEmpty).elementAtOrNull(1) ??
            ''
      : _address.value.queryParameters['tab'] ?? '';

  /// Opening the next record keeps the section being read.
  void open(Json row) => openId(row.id);
  void openId(String id, {String? tab}) => _go(id: id, tab: tab ?? _currentTab());
  void show(String tab) => _go(id: _selectedNow, tab: tab);
  void close() => _go();

  String? get _selectedNow => byPath
      ? Uri.parse(
          _address.value.path.substring(base.length),
        ).pathSegments.where((s) => s.isNotEmpty).firstOrNull
      : _address.value.queryParameters['id'];

  /// Actions live in the address, so any page can link to one and Back
  /// closes it.
  void act(String name, {String? on}) =>
      _go(id: _selectedNow, tab: _currentTab(), query: {'do': name, 'on': on});

  /// The same on a record that is not open yet, such as a lesson dropped on
  /// another day.
  void actOn(String id, String name, {String? on}) => _go(id: id, query: {'do': name, 'on': on});
  void create({String? on}) => _go(query: {'do': 'new', 'on': on});
  void endAction() => _go(id: _selectedNow, tab: _currentTab());

  (String, String?)? _saved;

  /// Names the record a form is creating. It opens once the form is done:
  /// while a form is saving, the page cannot be left.
  void opensNext(String id, {String? tab}) => _saved = (id, tab);

  /// Leaves a form that is done, for the record it made if there is one.
  void finish() {
    final saved = _saved;
    _saved = null;
    saved == null ? endAction() : openId(saved.$1, tab: saved.$2);
  }

  void setFilter(Map<String, String?> changes) {
    _checked.value = const {};
    nav.open(base, {..._kept, ...changes, 'offset': null});
  }

  // Some lists share a path and identify the list itself with a default view.
  void clearFilters() => nav.open(base, {'view': defaults['view']});

  void sortBy(String sort, bool descending) =>
      setFilter({'sort': sort, 'dir': descending ? 'desc' : null});

  void turnTo(int offset) {
    _checked.value = const {};
    nav.open(base, {..._kept, 'offset': offset <= 0 ? null : '$offset'});
  }

  void refresh() => page.refresh();

  late final _checked = own(LxVar<Set<String>>(const {}));
  Set<String> get checked => _checked();
  void check(Set<String> ids) => _checked.value = ids;

  /// Steps to the record before or after the open one.
  Json? neighbour(int delta) {
    final items = page().lastValue?.items ?? const [];
    final at = items.indexWhere((row) => row.id == selectedId);
    final to = at + delta;
    return at < 0 || to < 0 || to >= items.length ? null : items[to];
  }

  late final exporting = own(false.lx);

  /// Every row the filters match, not only the page on screen.
  Future<List<Json>> everything() async {
    final all = <Json>[];
    var offset = 0;
    while (true) {
      final next = await load(ListQuery({...filters.value, 'offset': '$offset'}));
      all.addAll(next.items);
      if (!next.more || next.items.isEmpty) return all;
      offset += next.items.length;
      if (offset > 20000) throw const Refusal('Too many rows');
    }
  }
}
