import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'guardian_fields.dart';
import 'guardian_profile_controller.dart';

class GuardianRelationshipController extends LevitController
    with LevitTimeMixin {
  GuardianRelationshipController(this.profile, this.link);
  final GuardianProfileController profile;
  final Json? link;
  late final _uri = profile.directory.shell.router.address;
  bool get active =>
      !isClosing &&
      !isClosed &&
      profile.manage &&
      _uri == profile.directory.shell.router.address;
  late final _initial = <String, dynamic>{
    'relationship': link?['relationship'] ?? 'parent',
    for (final key in linkFlags) key: link?[key] ?? key.startsWith('receives'),
    for (final key in linkDetails) key: link?[key],
  };
  late final _draft = own(LxVar<Json>(_initial, isSensitive: true));
  Json get draft => _draft.value;
  late final fields = {
    for (final key in linkDetails.skip(1))
      key: own(TextEditingController(text: link?[key])),
  };
  late final search = own(TextEditingController());
  late final _chosen = own(
    LxVar<String?>(link?['studentId'], isSensitive: true),
  );
  String? get chosen => _chosen.value;
  final _options = LxVar<List<Json>>([], isSensitive: true);
  List<Json> get options => _options.value;
  final _taken = LxVar<Set<int>>({});
  Set<int> get taken => _taken.value;
  final _busy = LxVar(false),
      _loading = LxVar(false),
      _error = LxVar(false),
      _more = LxVar(false);
  bool get busy => _busy.value;
  bool get loading => _loading.value;
  bool get error => _error.value;
  bool get more => _more.value;
  bool get dirty => chosen != link?['studentId'] || !mapEquals(draft, _initial);
  int _request = 0, _offset = 0;
  bool _saved = false;
  late final String linkId = newUuid();
  String get relation => draft['relationship'];
  int? get priority => draft['emergencyContactPriority'];
  Set<int> get priorities => {1, 2, 3, 4, 5, ?priority};
  Set<String> get relations => {...relationships, relation};
  bool get valid =>
      active &&
      chosen != null &&
      !loading &&
      !busy &&
      !error &&
      !taken.contains(priority);
  @override
  void onInit() {
    super.onInit();
    final router = profile.directory.shell.router;
    final uri = _uri;
    own(
      router.guardExit((next) async {
        if (!active || _saved || next == uri) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !busy;
      }),
    );
    if (link == null) {
      unawaited(load());
    } else {
      unawaited(choose(chosen!));
    }
  }

  void change(String key, dynamic value) =>
      _draft.value = {...draft, key: value == '' ? null : value};
  void find(String text) {
    _request++;
    _loading.value = true;
    debounce('lookup', const Duration(milliseconds: 250), load);
  }

  Future<void> load({bool append = false}) async {
    final request = ++_request;
    _loading.value = true;
    _error.value = false;
    try {
      if (!profile.canLink) return;
      final response = await profile.work.client.getStudentDirectory({
        'q': search.text.trim(),
        'offset': append ? _offset : 0,
        'limit': 20,
      });
      if (!active || request != _request) return;
      final records = rows(response['rows']);
      _offset = (append ? _offset : 0) + records.length;
      _more.value = records.isNotEmpty && _offset < (response['total'] as int);
      final linked = profile.links.map((link) => link['studentId']).toSet();
      _options.value = [
        if (append) ...options,
        for (final student in records)
          if (!linked.contains(student['id']) &&
              profile.work.forStudent(
                'STUDENT_READ',
                student['id'],
                student['classId'],
              ))
            student,
      ];
    } catch (_) {
      if (active && request == _request) _error.value = true;
    } finally {
      if (active && request == _request) _loading.value = false;
    }
  }

  Future<void> choose(String id) async {
    cancelTimer('lookup');
    final request = ++_request;
    _chosen.value = id;
    _error.value = false;
    _loading.value = true;
    try {
      final records = await profile.work.client.guardianLinks.listAll({
        'studentId': id,
      });
      if (active && request == _request) {
        _taken.value = {
          for (final row in records)
            if (row['guardianId'] != profile.id &&
                row['studentId'] == id &&
                row['schoolId'] == profile.work.schoolId &&
                row['emergencyContactPriority'] is int)
              row['emergencyContactPriority'] as int,
        };
      }
    } catch (_) {
      if (active && request == _request) _error.value = true;
    } finally {
      if (active && request == _request) _loading.value = false;
    }
  }

  Future<void> retry() => chosen == null ? load() : choose(chosen!);
  void clear() {
    _chosen.value = null;
    unawaited(load());
  }

  void cancel() {
    if (!busy && active) profile.dismiss();
  }

  Future<void> submit() async {
    if (!valid || _saved) return;
    _busy.value = true;
    try {
      final student =
          link?['student'] ??
          options.where((row) => row['id'] == chosen).firstOrNull;
      if (!profile.work.forStudent(
        'PARENT_MANAGE',
        chosen!,
        student?['classId'],
      )) {
        throw ApiError(403, null);
      }
      final payload = {'guardianId': profile.id, 'studentId': chosen, ...draft};
      if (link == null) {
        await profile.work.client.linkGuardianToStudent({
          'id': linkId,
          ...payload,
        });
      } else {
        await profile.work.client.updateGuardianStudentLink(payload);
      }
      if (active) {
        _saved = true;
        profile.saved();
      }
    } catch (_) {
      if (active) _error.value = true;
    } finally {
      if (active) _busy.value = false;
    }
  }
}
