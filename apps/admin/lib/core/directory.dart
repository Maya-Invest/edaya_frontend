import 'dart:async';
import 'dart:collection';

import 'package:levit_flutter/levit_flutter.dart';

import 'models.dart';
import 'session.dart';

/// Turns ids into names people recognise, everywhere in the product.
///
/// The API returns only ids next to most records. Names are looked up once,
/// shared by every page, and dropped when the operator changes.
class Directory extends LevitController {
  Directory(this.session);

  final Session session;

  late final _schools = own(LxMap<String, String>(isSensitive: true));

  /// The same people by operator id and by sign-in account.
  late final _operators = own(LxMap<String, String>(isSensitive: true));
  late final _subjects = own(LxMap<String, String>(isSensitive: true));
  late final _complete = own(false.lx);
  late final _unnamed = own(<String>{}.lx);
  late final _operatorsKnown = own(false.lx);

  /// The address each account created its school with.
  late final _owners = own(LxMap<String, String>(isSensitive: true));
  final _asked = <String>{};

  /// When a failed lookup may be asked again. A failure redraws the rows, which
  /// ask for the name once more, so without a pause it would repeat for ever.
  final _again = <String, DateTime>{};
  final _queue = Queue<String>();
  int _active = 0;
  bool _operatorsAsked = false;
  String? _owner;

  static const _lookup = [
    'SCHOOL_READ', 'OPERATIONS_READ', 'AUDIT_READ', 'NOTIFICATION_LOG_READ', //
    'SUPPORT_MANAGE', 'S2S_CLIENT_READ', 'S2S_CLIENT_MANAGE',
  ];

  bool get canLookup => session.canAny(_lookup);

  String? schoolName(String? id) {
    final names = _schools();
    if (id == null) return null;
    if (!names.containsKey(id)) scheduleMicrotask(() => _want(id));
    return names[id];
  }

  String? operatorName(String? id) {
    final name = _operators()[id] ?? _subjects()[id];
    if (id != null && name == null) scheduleMicrotask(_wantOperators);
    return name;
  }

  /// The address of the account that owns a school, from the invitation it
  /// used. Null while unknown, or when the school was not created by invitation.
  String? ownerAddress(String? account) {
    final known = _owners();
    if (account == null) return null;
    if (!known.containsKey(account)) scheduleMicrotask(() => unawaited(_wantOwner(account)));
    return known[account];
  }

  Future<void> _wantOwner(String account) async {
    if (isClosed) return;
    _sync();
    final key = 'owner $account';
    if (!session.can('INVITATION_READ')) return;
    if (_again[key] case final at? when DateTime.now().isBefore(at)) return;
    if (!_asked.add(key)) return;
    final reader = _owner;
    try {
      // The newest first, so a recent school is found on the first page.
      for (var offset = 0; offset < 1000; offset += 100) {
        final page = await session.api.listCreationInvitations({'offset': offset, 'limit': 100});
        if (isClosed || reader != _owner) return;
        final rows = [for (final item in page.items) Invitation(item)];
        _owners.value = {
          ..._owners.value,
          for (final row in rows)
            if (row.usedBy case final by? when row.status == 'consumed') by: row.email,
        };
        if (_owners.value.containsKey(account) || rows.length < 100) return;
      }
    } catch (_) {
      if (isClosed || reader != _owner) return;
      _again[key] = DateTime.now().add(const Duration(seconds: 30));
      _asked.remove(key);
    }
  }

  /// Whether a name is still on its way, so nobody sees an id flash by.
  bool namingSchool(String? id) =>
      id != null && canLookup && !_schools().containsKey(id) && !_unnamed().contains(id);

  bool namingOperator(String? id) =>
      id != null &&
      _operators()[id] == null &&
      _subjects()[id] == null &&
      session.can('USER_READ') &&
      !_operatorsKnown();

  /// Someone who acts for a school, or EDAYA itself, rather than an operator.
  bool isOutsider(String? id) =>
      id != null && _complete() && _operators()[id] == null && _subjects()[id] == null;

  /// Operators who can be offered by name, empty without permission.
  Map<String, String> get operatorsById {
    scheduleMicrotask(_wantOperators);
    return _operators();
  }

  /// The same people as the audit trail names them.
  Map<String, String> get operatorsBySubject {
    scheduleMicrotask(_wantOperators);
    return _subjects();
  }

  void rememberSchools(Iterable<School> rows) {
    final known = _schools.value;
    if (rows.every((r) => known[r.id] == r.name)) return;
    _schools.value = {...known, for (final r in rows) r.id: r.name};
  }

  Future<List<School>> search(String text, Future<void> cancelled) async {
    final result = await session.cancelledBy(cancelled).lookupSchools({
      'limit': 12,
      if (text.isNotEmpty) 'search': text,
    });
    final rows = [for (final item in result.items) School(item)];
    if (!isClosed) rememberSchools(rows);
    return rows;
  }

  void _sync() {
    final owner = session.operator?.id;
    if (owner == _owner) return;
    _owner = owner;
    _asked.clear();
    _again.clear();
    _queue.clear();
    _operatorsAsked = false;
    Levit.batch(() {
      _schools.value = {};
      _operators.value = {};
      _subjects.value = {};
      _owners.value = {};
      _complete.value = false;
      _unnamed.value = {};
      _operatorsKnown.value = false;
    });
  }

  void _want(String id) {
    if (isClosed) return;
    _sync();
    if (!canLookup) return;
    if (_again[id] case final at? when DateTime.now().isBefore(at)) return;
    if (!_asked.add(id)) return;
    _queue.add(id);
    _pump();
  }

  void _pump() {
    while (_active < 4 && _queue.isNotEmpty) {
      final id = _queue.removeFirst();
      _active++;
      unawaited(
        session.api
            .lookupSchools({'id': id, 'limit': 1})
            .then((result) {
              if (isClosed) return;
              rememberSchools([for (final item in result.items) School(item)]);
              if (!_schools.value.containsKey(id)) _unnamed.value = {..._unnamed.value, id};
            })
            .catchError((Object _) {
              // The id stays visible, and a page drawn later may ask again.
              _asked.remove(id);
              _again[id] = DateTime.now().add(const Duration(seconds: 30));
              if (!isClosed) _unnamed.value = {..._unnamed.value, id};
            })
            .whenComplete(() {
              _active--;
              if (!isClosed) _pump();
            }),
      );
    }
  }

  void _wantOperators() {
    if (isClosed) return;
    _sync();
    if (_operatorsAsked) return;
    _operatorsAsked = true;
    final me = session.operator;
    if (me == null) return;
    _operators.value = {me.id: me.email};
    _subjects.value = {me.subjectId: me.email};
    if (!me.can('USER_READ')) return;
    unawaited(
      session.api
          .list()
          .then((rows) {
            if (isClosed) return;
            final people = [for (final row in rows) PlatformUser(row)];
            Levit.batch(() {
              _operators.value = {for (final p in people) p.id: p.email};
              _subjects.value = {for (final p in people) p.subjectId: p.email};
              _complete.value = true;
            });
          })
          .catchError((Object _) {})
          .whenComplete(() {
            if (!isClosed) _operatorsKnown.value = true;
          }),
    );
  }

  void forgetOperators() {
    _operatorsAsked = false;
    _wantOperators();
  }
}
