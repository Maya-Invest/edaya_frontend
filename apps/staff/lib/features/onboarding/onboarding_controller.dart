import 'dart:async';

import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'data/onboarding_draft.dart';
import 'data/onboarding_service.dart';
import 'school/onboarding_school_controller.dart';
import 'staff/onboarding_staff_step.dart';
import 'structure/onboarding_structure_controller.dart';

enum SetupPhase { editing, sending, checking, ready, recover, failed }

class OnboardingController extends LevitController with LevitTasksMixin {
  OnboardingController(this.session, this.router)
    : draft = session.setup!,
      service = OnboardingService(session.work?.client ?? session.client());

  final StaffSession session;
  final StaffRouter router;
  final OnboardingDraft draft;
  final OnboardingService service;
  final _phase = LxVar(SetupPhase.editing);
  final _datasets = LxVar<List<DatasetChoice>>(const []);
  final _catalog = LxVar<DatasetCatalog?>(null);
  final _loading = LxVar(false);
  final _failure = LxVar(false);
  final _revision = LxVar(0);
  final _details = LxVar<Set<String>>(const {});
  late final scroll = own(ScrollController());
  late final heading = own(FocusNode(skipTraversal: true));
  String? get email => session.account?.email;
  bool get _active => !isClosed && session.setup == draft;
  bool get needsInvitation =>
      !draft.pendingInvitation && session.work == null && !draft.committed;
  SetupPhase get phase => _phase.value;
  bool get busy => phase == SetupPhase.sending || phase == SetupPhase.checking;
  bool get locked =>
      busy || phase == SetupPhase.ready || phase == SetupPhase.recover;
  bool get loading => _loading.value;
  bool get unavailable => _failure.value;
  bool get linked => session.work != null;
  DatasetCatalog? get catalog => _catalog.value;
  Set<String> get codes => {for (final row in _datasets.value) row.countryCode};
  String get _country =>
      OnboardingSchoolController.locations[draft.school.country]?.$1 ??
      draft.school.country;
  List<DatasetChoice> get choices {
    _revision.value;
    return _datasets.value
        .where((item) => item.countryCode == _country)
        .toList();
  }

  DatasetChoice? get selected => choices
      .where((e) => (id: e.id, version: e.version) == draft.pin)
      .firstOrNull;
  int get step =>
      int.tryParse(router.address.queryParameters['step'] ?? '') ??
      draft.reached;
  int get reached {
    _revision.value;
    return draft.reached;
  }

  @override
  void onInit() {
    super.onInit();
    if (needsInvitation) return;
    own(router.guardExit((_) async => !busy));
    LxWorker.onChangeDistinct(router.location, (_) => _focusTop());
    if (draft.committed) {
      unawaited(retryAccess());
    }
    unawaited(load());
  }

  void _focusTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active) return;
      if (scroll.hasClients) scroll.jumpTo(0);
      heading.requestFocus();
    });
  }

  void _save() {
    draft.save();
    _revision.value++;
  }

  Future<void> load() => runLatestOrNull<void>('catalog', (task) async {
    bool stale() => !_active || task.isCancelled;
    _failure.value = false;
    _loading.value = true;
    _catalog.value = null;
    try {
      final available = await service.listDatasets();
      if (stale()) return;
      _datasets.value = available;
      final choice =
          selected ??
          (draft.pin != null
              ? null
              : choices.where((item) => item.isDefault).firstOrNull ??
                    choices.firstOrNull);
      if (choice == null) {
        _failure.value = true;
        return;
      }
      draft.pin = (id: choice.id, version: choice.version);
      _save();
      final data = await service.getDataset(choice.id, choice.version);
      if (!stale()) _catalog.value = data;
    } on Object {
      if (!stale()) _failure.value = true;
    } finally {
      if (!stale()) _loading.value = false;
    }
  }, metadata: privateTask);

  void selectDataset(DatasetChoice? choice) {
    if (locked ||
        choice == null ||
        !choices.contains(choice) ||
        choice == selected) {
      return;
    }
    _resetStructure();
    draft.pin = (id: choice.id, version: choice.version);
    _save();
    go(2);
    unawaited(load());
  }

  void _resetStructure() {
    draft.pin = null;
    draft.templates = [];
    draft.levels = [];
    if (draft.reached > 2) draft.reached = 2;
  }

  void editSchool(SchoolInput school, String? owner) {
    if (locked) return;
    final changed = draft.school.country != school.country;
    draft.school = school;
    draft.ownerIdentifier = owner;
    if (changed) _resetStructure();
    _save();
    if (changed) unawaited(load());
  }

  void editStructure(List<String> templates, List<LevelInput> levels) {
    if (locked) return;
    draft.templates = List.of(templates);
    draft.levels = List.of(levels);
    _save();
  }

  void editStaff(List<StaffInput> invites, String? owner) {
    if (locked) return;
    draft.invites = List.of(invites);
    draft.ownerIdentifier = owner;
    _save();
  }

  void go(int value) {
    if (locked || value < 1 || value > reached) return;
    _phase.value = SetupPhase.editing;
    _details.value = {};
    router.replace('/onboarding?step=$value');
  }

  void next() {
    if (locked || step >= 4) return;
    if (step >= reached) draft.reached = step + 1;
    _save();
    go(step + 1);
  }

  void back() => go(step - 1);
  void security() {
    if (busy || !_active) return;
    router.open(
      Uri(
        path: '/account/security',
        queryParameters: {'return': 'onboarding', 'step': step.toString()},
      ),
    );
  }

  void signOut() {
    if (!busy) unawaited(session.logout());
  }

  bool expanded(String key) => _details.value.contains(key);
  void toggle(String key) {
    final next = {..._details.value};
    if (!next.remove(key)) next.add(key);
    _details.value = next;
  }

  List<({LevelInput row, DatasetLevel definition})> get configured {
    _revision.value;
    final byId = {
      for (final template in catalog?.templates ?? <DatasetTemplate>[])
        for (final level in template.gradeLevels) level.id: level,
    };
    return [
      for (final row in draft.levels)
        if (row.classCount > 0 && byId.containsKey(row.gradeLevelId))
          (row: row, definition: byId[row.gradeLevelId]!),
    ];
  }

  int get classCount =>
      configured.fold(0, (n, item) => n + item.row.classCount);
  int get subjectCount =>
      configured.fold(0, (n, item) => n + item.definition.subjects.length);

  List<StaffInput> get invitations =>
      draft.invites.where((row) => row.email.trim().isNotEmpty).toList();
  int get invalidStep {
    _revision.value;
    if (OnboardingSchoolController.validate(draft.school, codes).isNotEmpty) {
      return 1;
    }
    if (catalog == null ||
        selected == null ||
        !OnboardingStructureController.valid(
          catalog!,
          draft.templates,
          draft.levels,
        )) {
      return 2;
    }
    if (!validStaffInvites(
      draft.invites,
      email,
      ownerIdentifier: draft.ownerIdentifier,
    )) {
      return 3;
    }
    return 0;
  }

  Future<void> _verifyAccount() async {
    final snapshot = await session.auth.getSession();
    if (snapshot.data?.user.id != draft.accountId || !_active) {
      throw StateError('Account changed');
    }
  }

  Future<Membership?> _membership(String id) async {
    final profiles = await session.client().authorizationProfiles();
    return profiles
        .where((p) => p['kind'] == 'staff' && p['schoolId'] == id)
        .map(Membership.new)
        .firstOrNull;
  }

  Future<void> _checkAccess() async {
    _phase.value = SetupPhase.checking;
    final member = await _membership(draft.registeredSchoolId!);
    if (!_active) return;
    if (member == null) throw StateError('School not yet available');
    final grants = await session.client(member).effectiveGrants();
    if (!_active) return;
    if (grants.kind != 'staff' ||
        grants.schoolId != member.school ||
        grants.actorId != member.actor ||
        !grants.grants.any((g) => g.permission == 'WORKSPACE_ACCESS')) {
      throw StateError('Access unavailable');
    }
    _phase.value = SetupPhase.ready;
  }

  Future<void> retryAccess() => runJoin<void>('access', (task) async {
    _phase.value = SetupPhase.checking;
    try {
      await _verifyAccount();
      await _checkAccess();
    } on Object {
      if (_active) _phase.value = SetupPhase.recover;
    }
  }, metadata: privateTask);

  Future<void> finish() async {
    if (locked || step != 4 || needsInvitation) return;
    if (invalidStep != 0) {
      go(invalidStep);
      return;
    }
    var reload = false;
    await runJoin<void>('provision', (task) async {
      _phase.value = SetupPhase.sending;
      _focusTop();
      try {
        await _verifyAccount();
        final payload = buildProvisionPayload(
          school: draft.school,
          dataset: selected!,
          templates: draft.templates,
          levels: draft.levels,
          invites: draft.invites,
          ownerIdentifier: draft.ownerIdentifier,
          creationInvitationId: draft.invitationId,
        );
        final previous = draft.attempt;
        if (previous != null && !previous.matches(payload)) {
          final member = await _membership(previous.schoolId);
          if (!_active) return;
          if (member != null) {
            draft.recover();
            _save();
            reload = true;
            await _checkAccess();
            return;
          }
        }
        final attempt = previous != null && previous.matches(payload)
            ? previous
            : ProvisionAttempt.create(
                payload,
                schoolId: previous?.schoolId ?? draft.registeredSchoolId,
              );
        draft.attempt = attempt;
        _save();
        await service.provision(attempt);
        if (!_active) return;
        draft.recover();
        _save();
        await _checkAccess();
      } on Object {
        if (_active) {
          _phase.value = draft.committed
              ? SetupPhase.recover
              : SetupPhase.failed;
        }
      }
    }, metadata: privateTask);
    // A running task cannot start another one, so reload once it has ended.
    if (reload && _active) unawaited(load());
  }

  Future<void> finishLinked() async {
    if (locked || !linked || step < 3) return;
    _phase.value = SetupPhase.sending;
    try {
      await _verifyAccount();
      final result = await service.completeWizard();
      if (!_active) return;
      if (!result.wizardCompleted) throw StateError('Completion pending');
      _phase.value = SetupPhase.ready;
      await openDashboard();
    } on Object {
      if (_active) _phase.value = SetupPhase.failed;
    }
  }

  Future<void> openDashboard() async {
    if (phase != SetupPhase.ready || !_active) return;
    final id = draft.registeredSchoolId!;
    _phase.value = SetupPhase.checking;
    await session.restore(targetSchoolId: id);
    if (session.admission.value == Admission.ready &&
        session.account?.id == draft.accountId &&
        session.work?.schoolId == id) {
      draft.finish();
    }
  }
}
