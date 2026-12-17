import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

typedef ConversationPage = ({
  List<Json> items,
  int total,
  int unread,
  int offset,
});
typedef ConversationFilters = ({
  String search,
  String destination,
  String status,
  String order,
});
const statuses = ['all', 'awaiting_school', 'awaiting_guardian', 'resolved'];
const orders = ['latest', 'oldest_awaiting'];

class SchoolMessagesController extends ReadController<ConversationPage>
    with LevitTimeMixin {
  SchoolMessagesController(this.shell, this.badges)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final ShellDataController badges;
  Uri get uri => shell.router.address;
  String? get selected => uri.pathSegments.elementAtOrNull(2);
  bool has(String permission) =>
      work.scopes(permission).whereType<SchoolGrantScope>().isNotEmpty;
  List<String> get destinations => [
    'all',
    if (has('SCHOOL_MESSAGES_READ')) 'school',
    if (has('TEACHER_MESSAGES_REVIEW')) 'teacher',
  ];
  @override
  bool get canLoad => work.can('WORKSPACE_ACCESS') && destinations.length > 1;
  bool get active =>
      current &&
      canLoad &&
      const {'R096', 'R096D'}.contains(shell.route.milestone?.id);
  ConversationFilters get filters {
    final p = uri.queryParameters;
    final destination = p['type'] ?? p['view'];
    return (
      search: String.fromCharCodes((p['search'] ?? '').trim().runes.take(200)),
      destination: destinations.contains(destination) ? destination! : 'all',
      status: statuses.contains(p['status']) ? p['status']! : 'all',
      order: orders.contains(p['order']) ? p['order']! : 'latest',
    );
  }

  bool get filtered =>
      filters.search.isNotEmpty ||
      filters.status != 'all' ||
      filters.destination != 'all' ||
      filters.order != 'latest';
  late final search = own(TextEditingController(text: filters.search));
  late final scroll = own(ScrollController());
  final _tools = LxVar(false);
  bool get tools => _tools.value;
  void toggleTools() => _tools.value = !tools;
  static const optional = ['participants', 'activity', 'status'];
  late final _prefs = TablePreferences(work, 'school-messages', optional);
  late final _columns = own(LxVar(_prefs.read()));
  Set<String> get columns => Set.unmodifiable(_columns.value);
  void column(String? key) {
    final next = {...columns};
    if (key == null) {
      next.addAll(optional);
    } else if (optional.contains(key) && !next.remove(key)) {
      next.add(key);
    }
    _columns.value = next;
    _prefs.save(next);
  }

  int _count = 25;
  int _generation = 0;
  final _loading = LxVar(false), _failed = LxVar(false);
  bool get loading => _loading.value;
  bool get failed => _failed.value;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => filters, isSensitive: true), (
      v,
    ) {
      if (!active) return;
      cancelTimer('filter');
      _count = 25;
      if (search.text != v.search) {
        search.value = TextEditingValue(
          text: v.search,
          selection: TextSelection.collapsed(offset: v.search.length),
        );
      }
      if (scroll.hasClients) scroll.jumpTo(0);
      unawaited(refresh());
    });
  }

  void type(String value) => debounce(
    'filter',
    const Duration(milliseconds: 250),
    () => submit(value),
  );
  void submit(String value) => apply(term: value);
  int get additionalFilterCount {
    final f = filters;
    return [
      if (f.destination != 'all') f.destination,
      if (f.status != 'all') f.status,
      if (f.order != 'latest') f.order,
    ].length;
  }

  void setFilter(String key, String value) {
    switch (key) {
      case 'type':
        apply(type: value);
      case 'status':
        apply(status: value);
      case 'order':
        apply(order: value);
    }
  }

  void apply({
    String? term,
    String? type,
    String? status,
    String? order,
    bool reset = false,
  }) {
    cancelTimer('filter');
    if (!active || selected != null || shell.profileOpen) return;
    final q = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (key, _) =>
            const {'search', 'view', 'type', 'status', 'order'}.contains(key),
      );
    if (!reset) {
      final value = String.fromCharCodes(
        (term ?? search.text).trim().runes.take(200),
      );
      if (value.isNotEmpty) q['search'] = value;
      if ((type ?? filters.destination) != 'all') {
        q['type'] = type ?? filters.destination;
      }
      if ((status ?? filters.status) != 'all') {
        q['status'] = status ?? filters.status;
      }
      if ((order ?? filters.order) != 'latest') {
        q['order'] = order ?? filters.order;
      }
    } else {
      search.clear();
    }
    shell.router.replaceQuery(uri.replace(queryParameters: q));
  }

  void navigate(String? id, {bool reply = false}) {
    if (!active) return;
    cancelTimer('filter');
    final q = Map<String, dynamic>.of(uri.queryParametersAll)..remove('modal');
    if (reply) q['modal'] = 'reply';
    shell.router.open(
      Uri(
        pathSegments: ['', 'school', 'messages', ?id],
        queryParameters: q.isEmpty ? null : q,
      ),
    );
  }

  void verify(Json item) {
    if (item['schoolId'] != work.schoolId ||
        item['id'] is! String ||
        !const ['school', 'teacher'].contains(item['destination']) ||
        !destinations.contains(item['destination'])) {
      throw ApiError(403, null);
    }
  }

  Future<ConversationPage> _load(
    ConversationFilters f,
    int offset,
    int limit,
  ) async {
    final response = await work.client.listConversations({
      'offset': offset,
      'limit': limit,
      'order': f.order,
      if (f.destination != 'all') 'destination': f.destination,
      if (f.search.isNotEmpty) 'search': f.search,
      if (f.status != 'all') 'status': f.status,
    });
    final items = rows(response['items']);
    for (final row in items) {
      verify(row);
    }
    final int total = response['total'];
    return (
      items: items,
      total: total,
      offset: items.isEmpty ? total : offset + items.length,
      unread: response['unreadCount'] as int,
    );
  }

  @override
  Future<ConversationPage> read(LevitTaskContext task) async {
    final generation = ++_generation;
    final f = filters;
    _loading.value = false;
    _failed.value = false;
    final items = <String, Json>{};
    var offset = 0;
    late ConversationPage page;
    do {
      page = await _load(f, offset, (_count - offset).clamp(1, 100));
      task.throwIfCancelled();
      if (!active || generation != _generation) {
        throw StateError('Queue changed');
      }
      for (final row in page.items) {
        items[row['id']] = row;
      }
      offset = page.offset;
    } while (offset < page.total && offset < _count);
    return (
      items: items.values.toList(),
      offset: offset,
      total: page.total,
      unread: page.unread,
    );
  }

  Future<void> more() async {
    final previous = data;
    if (!active ||
        previous == null ||
        previous.offset >= previous.total ||
        loading) {
      return;
    }
    final generation = _generation;
    _loading.value = true;
    _failed.value = false;
    await runLatestOrNull<void>('more', (task) async {
      bool valid() => active && !task.isCancelled && generation == _generation;
      try {
        final next = await _load(filters, previous.offset, 25);
        if (!valid()) return;
        final items = <String, Json>{
          for (final row in [...previous.items, ...next.items])
            row['id'] as String: row,
        };
        _count = next.offset.clamp(25, 1 << 30);
        publish((
          items: items.values.toList(),
          offset: next.offset,
          total: next.total,
          unread: next.unread,
        ));
      } catch (e) {
        if (!valid()) return;
        _failed.value = true;
        if (e is ApiError && e.status == 401) unawaited(session.restore());
      } finally {
        if (valid()) _loading.value = false;
      }
    }, metadata: privateTask);
  }

  void reconcile() {
    if (!active) return;
    unawaited(refresh());
    unawaited(badges.refreshMessages());
  }
}
