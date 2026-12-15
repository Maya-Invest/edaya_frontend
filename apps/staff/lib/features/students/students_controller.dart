import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';

import 'dart:async';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_actions.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'roster_documents_controller.dart';
import 'student_fields.dart';

class StudentsController extends DirectoryController with DirectoryActions {
  StudentsController(AppShellController shell)
    : super(shell, Destination.students);

  bool get here => canLoad && shell.screen.value.destination == kind;
  bool get canCreate =>
      here &&
      work.scopes('STUDENT_CREATE').whereType<SchoolGrantScope>().isNotEmpty;
  String? get modal => directoryModal;
  bool get creating => modal == 'create' && canCreate;
  bool get subjectSelection =>
      here && selected == null && modal == 'subject-selection';
  void create() {
    if (!canCreate) return;
    cancelTimer('search');
    shell.router.open(query.address(changes: {'modal': 'create'}));
  }

  void dismiss() {
    if (here) shell.router.replaceQuery(query.address(id: selected));
  }

  void registered(String id) {
    if (!creating) return;
    select(false);
    unawaited(invalidate());
    unawaited(scope?.findOrNull<ShellDataController>()?.refreshClasses());
    shell.router.replace(query.address(id: id).toString());
  }

  bool allows(Json row, String permission) =>
      here && work.forStudent(permission, row['id'], row['classId']);

  final _opened = LxVar<String?>(null, isSensitive: true);
  late final _rowAnchor = own(FocusNode(debugLabel: 'Student row actions'));
  FocusNode? rowAnchor(String id) => id == _opened.value ? _rowAnchor : null;

  @override
  void open(Json row) {
    if (!here || selected != null) return;
    _opened.value = row['id'];
    super.open(row);
  }

  void rowAction(Json row, String action) {
    if (!here || selected != null) return;
    if (action == 'view') return open(row);
    if (action == 'edit-profile' && !allows(row, 'STUDENT_MANAGE') ||
        action == 'change-class' && !allows(row, 'ENROLLMENT_MANAGE')) {
      return;
    }
    if (!const {'edit-profile', 'change-class'}.contains(action)) return;
    _opened.value = row['id'];
    cancelTimer('search');
    shell.router.open(query.address(id: row['id'], changes: {'modal': action}));
  }

  @override
  Set<String> get defaultColumns => classId != null
      ? const {'average', 'attendance', 'status'}
      : const {'identifier', 'class', 'average', 'attendance', 'status'};
  @override
  Map<String, Field> columns(StaffLabels labels) {
    final base = fieldsFor(kind, classes, labels);
    return {
      'identifier': base[1],
      'class': base[2],
      'average': base[3],
      'attendance': (
        name: labels.studentField('attendance'),
        role: DeskField.number,
        sort: 'attendance',
        text: (r) => labels.studentValue(r, 'attendance'),
      ),
      'status': base[4],
      for (final key in [
        'firstName',
        'lastName',
        ...studentIdentityFields,
        'email',
        'accountState',
        'academicYear',
        'birthdate',
        'placementStatusLabel',
        'isRepeating',
        'guardian',
        'guardianContacts',
        if (work.can('STUDENT_HEALTH_READ')) ...studentHealthFields,
      ])
        key: (
          name: labels.studentField(key),
          role: DeskField.detail,
          sort: null,
          text: (r) => labels.studentValue(r, key),
        ),
    };
  }

  @override
  void saveColumns(Set<String> keys) {
    final was = visible;
    super.saveColumns(keys);
    if (keys
        .difference(was)
        .any(
          {
            'guardianContacts',
            'isRepeating',
            'placementStatusLabel',
            ...studentHealthFields,
          }.contains,
        )) {
      unawaited(refresh());
    }
  }

  String get _cardKey => 'student-cards-${work.account.id}-${work.schoolId}';
  @override
  int get cardColumns =>
      (int.tryParse(
                query.fields['cardColumns'] ?? preference(_cardKey) ?? '',
              ) ??
              3)
          .clamp(1, 5);
  @override
  List<DirectoryCommand> extraCommands(StaffLabels labels) {
    final docs = classId == null
        ? null
        : scope?.findOrNull<RosterDocumentsController>();
    return [
      if (docs != null)
        (
          label: labels.t('Liste et cartes d’élève', 'Roster and ID cards'),
          checked: null,
          run: docs.ready ? () => docs.request(labels.language) : null,
        ),
      if (showingList)
        for (var i = 1; i <= 5; i++)
          (
            label: labels.t('Colonnes par ligne · $i', 'Cards per row · $i'),
            checked: cardColumns == i,
            run: () => changeCardColumns(i),
          ),
    ];
  }

  void changeCardColumns(int count) {
    if (!here || count < 1 || count > 5) return;
    remember(_cardKey, '$count');
    shell.router.replaceQuery(
      query.address(changes: {'cardColumns': '$count'}),
    );
  }

  List<Json> get selectedStudents =>
      data?.records
          .where((row) => selection?.contains(row['id']) == true)
          .toList() ??
      const [];
  String? get selectedClass {
    final students = selectedStudents;
    if (students.isEmpty ||
        students.length != selection?.length ||
        students.any(
          (row) =>
              row['enrollmentId'] == null || !allows(row, 'ENROLLMENT_MANAGE'),
        )) {
      return null;
    }
    final groups = students.map((s) => s['classId']).toSet();
    return groups.length == 1 && classes.containsKey(groups.first)
        ? groups.first as String
        : null;
  }

  void chooseSubjects() {
    if (!here || selectedClass == null) return;
    shell.router.open(
      query.address(
        changes: {'modal': 'subject-selection', 'modalTarget': selectedClass},
      ),
    );
  }

  void changedSubjects() {
    if (!subjectSelection) return;
    dismiss();
    select(false);
    unawaited(invalidate());
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => selected != null), (open) {
      if (open || _opened.value == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!here || selected != null || creating || subjectSelection) return;
        _rowAnchor.traversalDescendants.firstOrNull?.requestFocus();
      });
    });
    LxWorker.onChangeDistinct(
      lxComputed(
        () => (
          query.fields['q'],
          query.fields['class'],
          query.fields['status'],
          query.fields['photoReview'],
          periodId,
        ),
        isSensitive: true,
      ),
      (_) => select(false),
    );
  }

  @override
  Json request(int offset) => {
    ...(super.request(offset)..remove('periodId')),
    'periodId': ?periodId,
  };

  @override
  Future<DirectoryData> fetch(Json input, LevitTaskContext task) async {
    final group = classId;
    if (group != null && !work.can('STUDENT_READ')) {
      throw ApiError(403, null);
    }
    final page = unpack(
      await work.client.getStudentDirectory(
        input,
        abortTrigger: task.cancelled,
      ),
      'rows',
    );
    if (group != null && page.records.any((row) => row['classId'] != group)) {
      throw ApiError(403, null);
    }
    if (page.records.any(
      (r) => r['schoolId'] != null && r['schoolId'] != work.schoolId,
    )) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    if (!current) return page;
    return (
      records: await studentColumns(work, [
        for (final row in page.records)
          {
            ...row,
            'academicBadge': switch (row['average']) {
              num avg when avg >= 16 => 'honor',
              num avg when avg > 0 && avg < 10 => 'warning',
              _ => null,
            },
          },
      ], visible),
      total: page.total,
    );
  }

  List<Json> get periods =>
      work.periods
          .where((p) => p['schoolId'] == null || p['schoolId'] == work.schoolId)
          .toList()
        ..sort((a, b) => a['startDate'].compareTo(b['startDate']));
  String? get periodId {
    if (classId == null) return null;
    final wanted = query.fields['periodId'];
    final choices = periods;
    if (choices.any((p) => p['id'] == wanted)) return wanted;
    final today = schoolToday(work);
    return (choices
            .where(
              (p) =>
                  p['startDate'].toString().split('T').first.compareTo(today) <=
                      0 &&
                  p['endDate'].toString().split('T').first.compareTo(today) >=
                      0,
            )
            .firstOrNull ??
        choices.lastOrNull)?['id'];
  }

  void choosePeriod(String id) {
    if (!here || classId == null || !periods.any((p) => p['id'] == id)) return;
    shell.router.replaceQuery(query.address(changes: {'periodId': id}));
  }

  @override
  Map<String, String> get classes {
    if (!current || !work.can('CLASS_READ')) return const {};
    final data = scope?.findOrNull<ShellDataController>();
    return data != null && identical(data.work, work)
        ? data.classNames
        : const {};
  }
}
