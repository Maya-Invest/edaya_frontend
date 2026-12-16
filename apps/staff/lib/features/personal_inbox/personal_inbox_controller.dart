import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'inbox_records.dart';

class PersonalInboxController extends PagedRecordsController
    with LevitTimeMixin {
  PersonalInboxController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final records = InboxRecords(work);
  Uri get uri => shell.router.address;
  InboxFilters get filters => filtersFrom(uri);
  String? get selected => uri.pathSegments.elementAtOrNull(2);
  bool get filtered => filters.status != null || filters.type != null;
  @override
  bool get canLoad => work.can('WORKSPACE_ACCESS');
  @override
  bool get active =>
      current &&
      canLoad &&
      const {'R001', 'R001D'}.contains(shell.route.milestone?.id);
  late final input = own(TextEditingController(text: filters.search));
  late final scroll = own(ScrollController());
  final _tools = LxVar(false);
  bool get editingColumns => _tools.value;
  void toggleColumns() => _tools.value = !editingColumns;
  static const optional = ['sender', 'type', 'received', 'status'];
  late final _prefs = TablePreferences(work, 'personal-inbox', optional);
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

  int _batch = inboxBatch;
  late final _focus = own(FocusNode());
  FocusNode? focus(String id) => _returnTo.value == id ? _focus : null;
  final _returnTo = LxVar<String?>(null, isSensitive: true);
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => filters, isSensitive: true), (
      next,
    ) {
      if (!active) return;
      cancelTimer('search');
      _syncInput();
      _batch = inboxBatch;
      if (scroll.hasClients) scroll.jumpTo(0);
      unawaited(refresh());
    });
    var previous = selected;
    LxWorker.onChangeDistinct(lxComputed(() => selected, isSensitive: true), (
      id,
    ) {
      if (!active) return;
      cancelTimer('search');
      _syncInput();
      if (id == null && previous != null) {
        _returnTo.value = previous;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (active && selected == null && _focus.context != null) {
            _focus.requestFocus();
          }
        });
      }
      previous = id;
    });
  }

  void _syncInput() {
    final value = filters.search;
    if (value != input.text) {
      input.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void type(String value) => debounce(
    'search',
    const Duration(milliseconds: 250),
    () => search(value),
  );
  void search(String value) => _apply(value, filters.status, filters.type);
  void clear() {
    input.clear();
    search('');
  }

  void facet(String key, String? value) {
    _apply(
      input.text,
      key == 'status' ? value : filters.status,
      key == 'type' ? value : filters.type,
    );
  }

  void reset() => _apply(input.text, null, null);
  void _apply(String text, String? status, String? type) {
    cancelTimer('search');
    if (!active || selected != null || shell.profileOpen) return;
    final params = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (key, _) => const {'search', 'status', 'type', 'offset'}.contains(key),
      );
    final term = searchTerm(text);
    if (term.isNotEmpty) params['search'] = term;
    if (status != null) params['status'] = status;
    if (type != null) params['type'] = type;
    shell.router.replaceQuery(uri.replace(queryParameters: params));
  }

  void open(String? id) {
    if (!active) return;
    cancelTimer('search');
    shell.router.open(uri.replace(pathSegments: ['', 'account', 'inbox', ?id]));
  }

  @override
  Future<RecordPage> fetchPage(int offset, LevitTaskContext task) async {
    final q = records.query(filters);
    final limit = offset == 0 ? _batch : inboxBatch;
    // Preserve ApiError for ReadController's session and permission handling.
    final response = await Future.wait<Object>([
      records.load(q, offset, limit),
      offset == 0
          ? work.client.messageDeliveries
                .count(q)
                .then((value) => value['count'] as int)
          : Future.value(data!.total!),
    ]);
    final items = response[0] as List<Json>;
    final total = response[1] as int;
    final end = offset + items.length;
    return (
      items: items,
      total: total,
      next: items.isNotEmpty && end < total ? end : null,
    );
  }

  Future<void> afterRead() async {
    if (!active) return;
    final loaded = data?.items.length ?? 0;
    _batch = loaded > inboxBatch ? loaded : inboxBatch;
    await refresh();
  }
}

class InboxMessageController extends ReadController<Json> {
  InboxMessageController(this.inbox, this.id)
    : super(inbox.session, inbox.work);
  final PersonalInboxController inbox;
  final String id;
  @override
  bool get canLoad => inbox.active && inbox.selected == id;
  bool get active => current && canLoad;
  String get recipient => inbox.shell.account;
  final _writing = LxVar(false);
  final _failed = LxVar(false);
  bool get writing => _writing.value;
  bool get failed => _failed.value;
  bool get unread => data?['status'] == 'sent';
  bool get canMark =>
      unread &&
      work
          .scopes('PERSONAL_COMMUNICATIONS_READ')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  @override
  Future<Json> read(LevitTaskContext task) async {
    final existing = inbox.data?.items
        .where((row) => row['id'] == id)
        .firstOrNull;
    return existing == null
        ? await inbox.records.item(id)
        : inbox.records.verified(existing, id);
  }

  @override
  void onInit() {
    super.onInit();
    own(inbox.shell.router.guardExit((_) async => !writing));
  }

  void back() {
    if (active && !writing) inbox.open(null);
  }

  // Availability comes from the current actor's authorized announcement read.
  bool get related => data?['announcementAvailable'] == true;
  void announcement() {
    if (!active || writing || !related) return;
    inbox.shell.router.open(
      Uri(
        pathSegments: ['', 'school', 'announcements', data!['announcementId']],
      ),
      from: inbox.uri,
    );
  }

  Future<void> markRead() async {
    if (!active || !canMark || writing) return;
    _writing.value = true;
    _failed.value = false;
    await runJoin<void>('mark-read', (task) async {
      try {
        final updated = await work.client.markDeliveryRead({'deliveryId': id});
        if (!active || task.isCancelled) return;
        inbox.records.verified(updated, id);
        if (updated['status'] != 'read') {
          throw const FormatException('Unconfirmed read');
        }
        publish({...data!, ...updated});
        await inbox.afterRead();
      } catch (error) {
        if (!active || task.isCancelled) return;
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
        _failed.value = true;
      } finally {
        if (current) _writing.value = false;
      }
    }, metadata: privateTask);
  }
}
