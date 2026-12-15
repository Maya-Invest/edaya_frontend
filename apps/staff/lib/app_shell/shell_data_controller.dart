import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

typedef _Supplement = ({
  List<Json> classes,
  Map<WorkspaceLink, int> counts,
  Map<String, int> activeByClass,
});

/// One instance per authorized staff workspace. A missing count stays absent,
/// including when the badge request fails or the corresponding grant expires.
class ShellDataController extends LevitController
    with LevitTasksMixin, LevitTimeMixin, LevitAppLifecycleMixin {
  ShellDataController(this.session, this.work);
  final StaffSession session;
  final Workspace work;
  final _shell = LxVar<LxStatus<_Supplement>>(LxWaiting(), isSensitive: true);
  final _self = LxVar<LxStatus<Json>>(LxWaiting(), isSensitive: true);
  final _schoolName = LxVar<String?>(null, isSensitive: true);
  String labelFor(Membership member) => member.school == work.schoolId
      ? _schoolName.value ?? member.label
      : member.label;

  void updateSchool(Json school) {
    if (!current || school['id'] != work.schoolId) return;
    work.catalog['school'] = {...?work.catalog['school'] as Json?, ...school};
    _schoolName.value = school['name'];
  }

  final _yearLabel = LxVar<String?>(null, isSensitive: true);
  String? get yearLabel => _yearLabel.value ?? work.year?['name'];

  /// A change of active year requires a client bound to that year's grants.
  Future<void> refreshAcademicContext() async {
    if (!current) return;
    final success = await runLatestOrNull<bool>('academic-context', (
      task,
    ) async {
      final context = await work.client.getAcademicContext({
        'schoolId': work.schoolId,
      }, abortTrigger: task.cancelled);
      if (task.isCancelled || !current) return false;
      final years = yearsFor(context, work.member);
      final active = years.where((y) => y['id'] == work.yearId).firstOrNull;
      if (active == null && (work.yearId != null || years.isNotEmpty)) {
        await session.restore(targetSchoolId: work.schoolId);
        return true;
      }
      final periods = rows(context['periods']);
      if (periods.any(
        (p) => p['schoolId'] != null && p['schoolId'] != work.schoolId,
      )) {
        throw const FormatException('Period school mismatch');
      }
      work.catalog.addAll({'years': years, 'periods': periods});
      if (active != null) {
        work.year?.addAll(active);
        _yearLabel.value = active['name'];
      }
      return true;
    }, metadata: privateTask);
    if (current && success != true) {
      throw StateError('Catalog refresh superseded');
    }
  }

  final _messages = LxVar<int?>(null, isSensitive: true);
  bool get current =>
      !isClosed &&
      identical(session.work, work) &&
      work.grants.kind == 'staff' &&
      work.grants.actorId == work.member.actor &&
      work.grants.schoolId == work.schoolId &&
      work.can('WORKSPACE_ACCESS');

  bool get loading => current && _shell.value is LxWaiting;
  bool get failed => current && _shell.value is LxError;
  bool get profileLoading => current && _self.value is LxWaiting;
  Json? get profile => switch (_self.value) {
    LxSuccess<Json>(:final value) when current => value,
    LxWaiting<Json>(:final lastValue) when current => lastValue,
    _ => null,
  };
  _Supplement? get _data => switch (_shell.value) {
    LxSuccess<_Supplement>(:final value) when current => value,
    LxWaiting<_Supplement>(:final lastValue) when current => lastValue,
    _ => null,
  };
  List<Json> get classes =>
      work.can('CLASS_READ') ? _data?.classes ?? const [] : const [];
  late final _classNames = lxComputed(
    () => Map<String, String>.unmodifiable({
      for (final row in classes) row['id'] as String: row['name'] as String,
    }),
    equals: mapEquals,
    eager: true,
    isSensitive: true,
  );
  Map<String, String> get classNames => _classNames.value;
  Map<String, int> get activeEnrollmentCountsByClass =>
      work.can('SCHOOL_STRUCTURE_READ') || work.can('SCHOOL_CONFIGURE')
      ? _data?.activeByClass ?? const {}
      : const {};
  Future<void> refreshClasses() async {
    if (current) await _loadSupplement();
  }

  bool get _canReadMessages =>
      current && WorkspaceLink.schoolMessages.allows(work.can);
  int? get unresolvedCount => _canReadMessages ? _messages.value : null;
  int? badge(WorkspaceLink link) {
    if (!current || !link.allows(work.can)) return null;
    if (link == WorkspaceLink.schoolMessages) return unresolvedCount;
    return _data?.counts[link];
  }

  @override
  void onInit() {
    super.onInit();
    _visible = switch (WidgetsBinding.instance.lifecycleState) {
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => false,
      _ => true,
    };
    unawaited(refresh());
  }

  Future<void> refresh() async {
    if (!current) return;
    await Future.wait([_loadSupplement(), refreshProfile(), refreshMessages()]);
  }

  Future<void> refreshProfile() async {
    if (!current) return;
    _self.value = LxWaiting.fromPrevious(_self.value);
    await runLatestOrNull<void>('own-profile', (task) async {
      try {
        final actor = work.member.actor;
        final row = await work.client.staffMembers.get(actor);
        if (task.isCancelled || !current) return;
        if (row['schoolId'] != work.schoolId ||
            row['id'] != actor ||
            row['isActive'] == false ||
            row['accountKind'] != 'human') {
          throw ApiError(403, null);
        }
        _self.value = LxSuccess(Map<String, dynamic>.unmodifiable(row));
      } catch (error, trace) {
        if (!task.isCancelled && current) _self.value = LxError(error, trace);
      }
    }, metadata: privateTask);
  }

  Future<void> _loadSupplement() async {
    _shell.value = LxWaiting.fromPrevious(_shell.value);
    await runLatestOrNull<void>('shell', (task) async {
      try {
        final response = await work.client.getStaffShellSupplement({
          'schoolId': work.schoolId,
        }, abortTrigger: task.cancelled);
        if (task.isCancelled || !current) return;
        final Json counts = response['counts'];
        final groups = rows(response['classes']);
        if (counts['schoolId'] != work.schoolId ||
            groups.any((g) => g['schoolId'] != work.schoolId)) {
          throw ApiError(403, null);
        }
        final relevant = groups.where(
          (g) =>
              g['academicYearId'] == work.yearId &&
              g['id'] is String &&
              g['name'] is String,
        );
        final list = List<Json>.unmodifiable(
          relevant.map((g) => Map<String, dynamic>.unmodifiable(g)),
        );
        final totals = <WorkspaceLink, int>{};
        for (final entry in const {
          WorkspaceLink.students: 'studentCount',
          WorkspaceLink.guardians: 'guardianCount',
          WorkspaceLink.staff: 'staffCount',
          WorkspaceLink.teachers: 'teacherCount',
        }.entries) {
          final number = counts[entry.value];
          if (number is int && number >= 0 && entry.key.allows(work.can)) {
            totals[entry.key] = number;
          }
        }
        // Restricted staff may only see active enrollment counts in the
        // classes returned by Rust for the selected year.
        final active = counts['activeEnrollmentCountsByClass'];
        if (totals[WorkspaceLink.students] == 0 &&
            work.can('ENROLLMENT_READ') &&
            active is Json) {
          totals[WorkspaceLink.students] = list
              .map((g) => active[g['id']])
              .whereType<int>()
              .where((n) => n > 0)
              .fold<int>(0, (a, b) => a + b);
        }
        final activeByClass = <String, int>{};
        if (active is Json) {
          for (final group in list) {
            final id = group['id'] as String;
            final count = active[id] ?? 0;
            if (count is int && count >= 0) activeByClass[id] = count;
          }
        }
        _shell.value = LxSuccess((
          classes: list,
          counts: totals,
          activeByClass: Map<String, int>.unmodifiable(activeByClass),
        ));
      } catch (error, trace) {
        if (!task.isCancelled && current) _shell.value = LxError(error, trace);
      }
    }, metadata: privateTask);
  }

  // Poll only unresolved conversations, independent of inbox filters.
  static const _poll = 'unresolved-messages';
  bool _visible = true;
  int _seconds = 15;

  Future<void> refreshMessages() async {
    if (!current || !_visible) return;
    cancelTimer(_poll);
    if (!_canReadMessages) {
      taskEngine.cancel(_poll);
      _messages.value = null;
      return;
    }
    await runLatestOrNull<void>(_poll, (task) async {
      final previous = unresolvedCount;
      int? count;
      try {
        final response = await work.client.getUnresolvedConversationCount(
          {},
          abortTrigger: task.cancelled,
        );
        final value = response['count'];
        if (value is int && value >= 0) count = value;
      } on Object {
        // Badge failures never replace the page or show a false zero.
      }
      if (task.isCancelled || !_visible || !_canReadMessages) return;
      _messages.value = count;
      _seconds = previous != null && count == previous
          ? (_seconds * 2).clamp(15, 60)
          : 15;
      debounce(
        _poll,
        Duration(seconds: _seconds),
        () => unawaited(refreshMessages()),
      );
    }, metadata: privateTask);
  }

  void grantsChanged() {
    if (isClosed) return;
    cancelTimer(_poll);
    taskEngine.cancelAll();
    _messages.value = null;
    if (current) unawaited(refresh());
  }

  void _suspend() {
    _visible = false;
    cancelTimer(_poll);
    taskEngine.cancel(_poll);
  }

  @override
  void onAppHidden() => _suspend();
  @override
  void onAppPaused() => _suspend();
  @override
  void onAppDetached() => _suspend();
  @override
  void onAppResumed() {
    if (_visible) return;
    _visible = true;
    _seconds = 15;
    unawaited(refreshMessages());
  }
}
