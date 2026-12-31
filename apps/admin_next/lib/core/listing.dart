import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'errors.dart';
import 'nav.dart';
import 'session.dart';

class ListPage<T> {
  const ListPage(this.items, {this.offset = 0, this.total, this.more = false, this.next});

  final List<T> items;
  final int offset;
  final int? total;
  final bool more;

  /// Where the next page starts when the server decides.
  final int? next;
}

const pageSize = 25;

/// What every list page shares: filters and selection from the URL, a page of
/// rows that reloads when the filters change, and the action open in the panel.
abstract class ListingController<T> extends LevitController {
  ListingController(this.session, this.nav, {required this.path});

  final Session session;
  final Nav nav;
  final String path;

  Future<ListPage<T>> load(Map<String, String> query, int offset);
  String idOf(T item);

  late final _query = PageQuery(nav, path);
  late final query = lxComputed(_query.read, equals: PageQuery.same, isSensitive: true);

  /// The part of the query that decides which rows load.
  late final _filters = lxComputed(
    () => {...query()}
      ..remove('id')
      ..remove('back')
      ..remove('new')
      ..remove('for'),
    equals: PageQuery.same,
    isSensitive: true,
  );

  late final rows = lxAsyncComputed<ListPage<T>>(
    () {
      final filters = _filters();
      return load(filters, int.tryParse(filters['offset'] ?? '')?.clamp(0, 1 << 30) ?? 0);
    },
    emitWaitingOnRecompute: true,
    isSensitive: true,
  );

  /// The action the panel shows instead of the record. Reset by selection.
  late final _action = own(LxVar<(String, String?)?>(null));
  bool _outdated = false;

  String? get selectedId => query()['id'];

  T? get selected {
    final id = selectedId;
    if (id == null) return null;
    final page = rows().lastValue;
    return page?.items.where((item) => idOf(item) == id).firstOrNull;
  }

  /// The school a new record should start from.
  String get presetSchool => query()['for'] ?? '';

  String? get action {
    if (query()['new'] == '1') return 'create';
    final value = _action();
    return value != null && value.$2 == selectedId ? value.$1 : null;
  }

  String filter(String key) => query()[key] ?? '';
  String? filterOrNull(String key) => query()[key];
  bool get filtered => _filters().keys.any((k) => k != 'offset' && k != 'view');

  void setFilter(Map<String, String?> changes) =>
      nav.set({...changes, 'offset': null, 'back': null, 'id': null, 'new': null, 'for': null});
  void clearFilters() => nav.open(path);

  void open(T item) => nav.set({'id': idOf(item), 'new': null, 'for': null});
  void close() {
    _action.value = null;
    if (_outdated) refresh();
    _outdated = false;
    final now = query.value;
    if (now.containsKey('id') || now.containsKey('new')) {
      nav.set({'id': null, 'new': null, 'for': null});
    }
  }

  void act(String name) => _action.value = (name, query.value['id']);

  /// Creating lives in the URL so any page can link to it.
  void create() => nav.set({'new': '1', 'id': null});
  void endAction() {
    _action.value = null;
    // After a conflict the open form keeps its version, so a second submit can
    // never overwrite someone else's change. Closing it loads the current one.
    if (_outdated) refresh();
    _outdated = false;
    if (query.value.containsKey('new')) nav.set({'new': null, 'for': null});
  }

  void refresh() => rows.refresh();

  void next(ListPage<T> page) {
    final back = [...filter('back').split(',').where((v) => v.isNotEmpty), '${page.offset}'];
    nav.set({
      'offset': '${page.next ?? page.offset + pageSize}',
      'back': back.skip(back.length > 60 ? back.length - 60 : 0).join(','),
      'id': null,
    });
  }

  void previous(ListPage<T> page) {
    final back = filter('back').split(',').where((v) => v.isNotEmpty).toList();
    final to = back.isEmpty ? page.offset - pageSize : int.tryParse(back.removeLast()) ?? 0;
    nav.set({'offset': to <= 0 ? null : '$to', 'back': back.join(','), 'id': null});
  }

  /// Runs a change and turns a refusal into words for the form that asked.
  Future<String?> attempt(String Function(String, String) t, Future<void> Function() change) async {
    try {
      await change();
      if (!isClosed) refresh();
      return null;
    } catch (error) {
      _outdated = _outdated || errorCode(error) == 'ADMIN_REVISION_CONFLICT';
      return describeError(error, t);
    }
  }
}

/// Lists without a total ask for one extra row to know if more exist.
ListPage<T> probe<T>(List<T> items, int offset) =>
    ListPage(items.take(pageSize).toList(), offset: offset, more: items.length > pageSize);

typedef FormResult = Future<String?> Function(FormValues values);
