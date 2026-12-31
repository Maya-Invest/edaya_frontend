import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart' hide AuthTerms;
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'book.dart';
import 'errors.dart';
import 'json.dart';
import 'money.dart';
import 'nav.dart';
import 'portraits.dart';
import 'preferences.dart';
import 'session.dart';
import 'storage.dart';
import 'workspace.dart';

export 'package:edaya_api_client/edaya_api_client.dart' hide AuthTerms;
export 'json.dart';
export 'workspace.dart';

/// Application services, found in the root scope.
extension Services on BuildContext {
  Session get session => levit.find<Session>();
  Nav get nav => levit.find<Nav>();
  Book get book => levit.find<Book>();
  Preferences get preferences => levit.find<Preferences>();
  Drafts get drafts => levit.find<Drafts>();
  Portraits get portraits => levit.find<Portraits>();

  /// The open school and year. Only pages inside the shell may ask.
  Workspace get work => session.desk;
  SchoolClient get api => work.client;
  bool can(String permission) => work.can(permission);
  bool canAny(Iterable<String> permissions) => permissions.any(work.can);

  String money(Object? minor, [String? currency]) => moneyText(work, lang, minor, currency);

  /// Runs a change for a form: null when it worked, otherwise what to say.
  Future<String?> attempt(Future<void> Function() change) async {
    final t = lang.t;
    try {
      await change();
      return null;
    } catch (error) {
      return describeError(error, t);
    }
  }
}

/// Money as the school writes it. The server counts in minor units.
String moneyText(Workspace work, Lang lang, Object? minor, [String? currency]) {
  final value = minor is num ? minor.toInt() : int.tryParse('$minor');
  if (value == null) return '—';
  final code = currency ?? work.currency;
  return code == null ? lang.number(value) : FinanceAmount(code).format(value, lang.code);
}

/// Half-typed forms, kept for this tab, this person, this school and year.
class TabDrafts implements DraftStore {
  TabDrafts(this.session);
  final Session session;

  String? _key(String key) {
    final work = session.work;
    final owner = work == null
        ? session.account?.id
        : '${work.account.id}:${work.schoolId}:${work.yearId}';
    return owner == null ? null : 'draft:$owner:$key';
  }

  @override
  Map<String, Object?>? read(String key) {
    final at = _key(key);
    final raw = at == null ? null : tabValue(at);
    if (raw == null) return null;
    try {
      return Map<String, Object?>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  @override
  void write(String key, Map<String, Object?>? values) {
    final at = _key(key);
    if (at == null) return;
    try {
      rememberInTab(at, values == null ? null : jsonEncode(values));
    } catch (_) {
      // A value that cannot be stored is only lost by a reload.
    }
  }
}

/// One lifetime for everything the pages share.
void configureServices(LevitScope scope, Session Function() session) {
  scope.put(Preferences.new);
  scope.put(Nav.new);
  final admitted = scope.put<Session>(session);
  scope.put(() => Drafts(store: TabDrafts(admitted)));
  scope.put(() => Book(admitted));
  scope.put(() => Portraits(admitted));
}

/// Reads something, shows it, and reads it again when a change touches one of
/// [topics]. Give it a key that names what is read.
class Reads<T> extends StatefulWidget {
  const Reads({
    super.key,
    required this.load,
    required this.builder,
    this.topics = const [],
    this.waiting,
    this.failed,
  });

  final Future<T> Function() load;
  final List<String> topics;
  final Widget Function(BuildContext context, T value) builder;
  final Widget? waiting;
  final Widget Function(BuildContext context, Object error, VoidCallback retry)? failed;

  @override
  State<Reads<T>> createState() => _ReadsState<T>();
}

class _ReadsState<T> extends State<Reads<T>> with LevitStateMixin {
  late final Session _session;
  bool _ready = false;
  late final _value = own(
    lxAsyncComputed<T>(
      () {
        _session.watch(widget.topics);
        return widget.load();
      },
      emitWaitingOnRecompute: true,
      isSensitive: true,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _session = context.session;
    _ready = true;
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = _value();
    final last = status.lastValue;
    if (status case LxError(:final error)) {
      return widget.failed?.call(context, error, _value.refresh) ??
          (forbidden(error)
              ? EmptyState(
                  icon: Icons.lock_outline,
                  title: context.t('No access', 'Accès refusé'),
                  detail: describeRead(error, context.t),
                )
              : FailedState(message: describeRead(error, context.t), retry: _value.refresh));
    }
    if (last == null && status.isWaiting) return widget.waiting ?? const LoadingState();
    return widget.builder(context, last as T);
  });
}

/// Values by name for quick lookups in cells.
Map<String, String> namesOf(Iterable<Json> rows, [String field = 'name']) => {
  for (final row in rows) row.id: row.s(field),
};
