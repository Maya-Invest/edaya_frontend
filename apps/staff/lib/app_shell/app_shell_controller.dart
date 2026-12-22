import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/features/account_profile/account_profile_service.dart';

enum AccountAction {
  profile,
  notifications,
  security,
  ownership,
  support,
  logout,
}

class AppShellController extends LevitController with LevitTimeMixin {
  AppShellController(this.session, this.router, this.work);
  final StaffSession session;
  final StaffRouter router;
  final Workspace work;
  late final _route = lxComputed(
    () => StaffRoute(router.location.value, work),
    isSensitive: true,
  );
  StaffRoute get route => _route.value;

  // Only inputs that select the mounted page belong at this boundary.
  // Feature controllers observe their own record, tab and query.
  late final screen = lxComputed(
    () {
      final r = route;
      return (
        milestone: r.milestone?.id,
        denied: r.denied,
        allowed: r.allowed,
        destination: r.destination,
        collection: r.collection,
        classId: r.classId,
        reportId: r.milestone?.id == 'R012' ? r.id : null,
      );
    },
    eager: true,
    isSensitive: true,
  );
  bool get current => !isClosed && session.work == work;
  ShellDataController? get _data => scope?.findOrNull<ShellDataController>();
  String? get selectedClass => _selectedClass.value;
  late final _selectedClass = lxComputed(
    () {
      final classes = _data?.classNames;
      if (classes == null || classes.isEmpty) return null;
      final id = route.classId;
      return classes.containsKey(id) ? id : classes.keys.first;
    },
    eager: true,
    isSensitive: true,
  );

  bool _daily(String? id) =>
      _data?.classes.any(
        (row) => row['id'] == id && row['attendanceMode'] == 'daily',
      ) ==
      true;
  List<WorkspaceLink> get entries => WorkspaceNavigation.visible(
    work.can,
    classId: selectedClass,
    dailyAttendance: _daily(selectedClass),
  );
  void chooseClass(String id) {
    if (!current || _data?.classNames.containsKey(id) != true) return;
    final links = WorkspaceNavigation.visible(
      work.can,
      classId: id,
      dailyAttendance: _daily(id),
    ).where((link) => link.module == WorkspaceModule.classes);
    final target = links.contains(activeLink) ? activeLink : links.firstOrNull;
    if (target != null) router.open(target.uri(classId: id));
  }

  WorkspaceLink? get activeLink => _activeLink.value;
  late final _activeLink = lxComputed(
    () => route.from == null
        ? route.milestone?.link
        : route.classId == null
        ? WorkspaceLink.students
        : WorkspaceLink.classStudents,
    eager: true,
    isSensitive: true,
  );
  final _ownerRevoked = LxVar(false, isSensitive: true);
  bool get showSchoolOwnership =>
      current && work.isSchoolOwner && !_ownerRevoked.value;
  void updateOwnership(bool owner) {
    if (current) _ownerRevoked.value = !owner;
  }

  bool get profileOpen =>
      route.uri.queryParameters['modal'] == 'account-profile';
  late final accountTrigger = own(FocusScopeNode(debugLabel: 'Account menu'));

  @override
  void onInit() {
    super.onInit();
    _watchGrants();
    LxWorker.onChangeDistinct(lxComputed(() => profileOpen), (open) {
      if (open) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!current || profileOpen) return;
        accountTrigger.traversalDescendants.firstOrNull?.requestFocus();
      });
    });
  }

  void _watchGrants() {
    final now = DateTime.now();
    final boundaries =
        work.grants.grants
            .expand((grant) => [grant.startsAt, grant.endsAt])
            .nonNulls
            .where((time) => time.isAfter(now))
            .toList()
          ..sort();
    if (boundaries.isEmpty) return;
    // Browser timers have a signed 32-bit millisecond limit.
    final first = boundaries.first;
    final remaining = first.difference(now);
    const maximum = Duration(days: 20);
    debounce('grants', remaining > maximum ? maximum : remaining, () {
      if (!current) return;
      if (first.isAfter(DateTime.now())) {
        _watchGrants();
      } else {
        unawaited(session.restore(selected: work.member, yearId: work.yearId));
      }
    });
  }

  late final _identity = lxComputed(() {
    final record = scope?.findOrNull<ShellDataController>()?.profile;
    return record == null ? null : AccountStaff.fromRecord(record, work);
  }, isSensitive: true);
  AccountStaff? get identity => _identity.value;

  String get account {
    final display = identity?.displayName.trim();
    if (display != null && display.isNotEmpty) return display;
    final name = work.account.name?.trim();
    return name == null || name.isEmpty ? work.account.email : name;
  }

  late final _pinned = own(LxVar(preference(_pinKey) != 'false'));
  String get _pinKey => 'pin-${work.account.id}';
  bool get pinned => _pinned.value;
  void pin() {
    _pinned.value = !pinned;
    remember(_pinKey, pinned.toString());
  }

  void navigate(WorkspaceLink entry) {
    if (current && entries.contains(entry)) {
      router.openMain(entry.uri(classId: selectedClass));
    }
  }

  void dashboard() => navigate(WorkspaceLink.dashboard);

  Future<void> accountAction(AccountAction action) async {
    if (!current) return;
    switch (action) {
      case AccountAction.logout:
        if (await router.canLeave(Uri(path: '/login')) && current) {
          await session.logout();
        }
      case AccountAction.ownership:
        if (showSchoolOwnership &&
            route.milestone != WorkspaceNavigation.schoolOwnership) {
          router.openRelated(
            Uri(path: WorkspaceNavigation.schoolOwnership.pattern),
          );
        }
      case AccountAction.support:
        router.openRelated(
          Uri(path: '/support', queryParameters: {'schoolId': work.schoolId}),
        );
      default:
        if (profileOpen) return;
        final currentRoute = route;
        router.open(
          currentRoute.uri.replace(
            queryParameters: {
              ...currentRoute.uri.queryParametersAll,
              'modal': 'account-profile',
              'modalTab': action.name,
            },
          ),
          from: currentRoute.from,
        );
    }
  }

  Future<void> switchSchool(
    Future<SchoolSelection?> Function() pick, {
    void Function()? closeDrawer,
  }) async {
    final selected = await pick();
    if (!current ||
        selected == null ||
        (selected.member == work.member && selected.year == work.yearId)) {
      return;
    }
    if (!await router.canLeave(Uri(path: Destination.dashboard.path)) ||
        !current) {
      return;
    }
    closeDrawer?.call();
    router.go(Destination.dashboard);
    await session.restore(selected: selected.member, yearId: selected.year);
  }
}
