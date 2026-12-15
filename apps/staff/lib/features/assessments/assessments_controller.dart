import 'dart:async';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'assessment.dart';

class AssessmentsController extends ReadController<AssessmentBook> {
  AssessmentsController(this.shell, this.group)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String group;
  Uri get uri => shell.router.address;
  String? get id => shell.route.id;
  Assessment? get item => data?.find(id);
  bool get task => uri.queryParameters['task'] == 'grade-entry';
  String? get modal => task ? 'grade-entry' : uri.queryParameters['modal'];
  String? get target =>
      uri.queryParameters[task ? 'taskTarget' : 'modalTarget'];
  String? get panel => uri.queryParameters[task ? 'taskPanel' : 'modalTab'];
  String get tab => uri.pathSegments.last;
  String get kind => assessmentKinds.contains(uri.queryParameters['kind'])
      ? uri.queryParameters['kind']!
      : 'all';
  List<Json> get periods => schoolPeriods(work);
  Json? get period => data?.period ?? _selection;
  Json? get _selection => schoolPeriod(work, uri);
  @override
  bool get canLoad =>
      work.yearId != null &&
      _selection != null &&
      WorkspaceLink.evaluations.allows(work.can);
  bool get active =>
      current &&
      canLoad &&
      shell.route.classId == group &&
      shell.route.milestone?.link == WorkspaceLink.evaluations;
  List<Assessment> get matches =>
      data?.items.where((r) => kind == 'all' || kind == r.kind).toList() ?? [];
  bool get create => active && data?.available.isNotEmpty == true;
  bool canEdit(Assessment row) =>
      active && data?.manages(row.row['classSubjectId']) == true;
  bool canGrade(Assessment row) =>
      active &&
      data?.locked == false &&
      data?.allows('GRADE_MANAGE', row.row['classSubjectId']) == true;
  bool get validate => active && data?.group.allows('GRADE_VALIDATE') == true;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(
        () => (
          period: _selection?['id'],
          implicit: !uri.queryParameters.containsKey('periodId'),
          target: id,
        ),
        isSensitive: true,
      ),
      (next) {
        if (!active) return;
        final book = data;
        // A known detail belongs to this book. Bare links can instead
        // require a search in another term, even on browser Back.
        if (book != null) {
          final sameTerm = book.period['id'] == next.period;
          if (next.target == null) {
            if (sameTerm) return;
          } else if ((sameTerm || next.implicit) &&
              book.find(next.target) != null) {
            return;
          }
        }
        unawaited(refresh());
      },
    );
  }

  @override
  Future<AssessmentBook> read(LevitTaskContext task) async {
    final selected = _selection!;
    final target = id;
    final implicit = !uri.queryParameters.containsKey('periodId');
    final book = await AssessmentBook.load(work, group, selected);
    // Bare assessment links and old homework URLs carry no term.
    if (implicit && target != null && book.find(target) == null) {
      for (final alternative in periods.reversed) {
        if (task.isCancelled || !active || id != target) break;
        if (alternative['id'] == selected['id']) continue;
        final candidate = await AssessmentBook.load(work, group, alternative);
        if (candidate.find(target) != null) return candidate;
      }
    }
    return book;
  }

  void filter({String? type, String? term}) {
    if (!active || id != null || modal != null) return;
    final params = Map<String, dynamic>.of(uri.queryParametersAll);
    if (type == 'all') {
      params.remove('kind');
    } else if (assessmentKinds.contains(type)) {
      params['kind'] = type;
    }
    if (term != null && periods.any((p) => p['id'] == term)) {
      rememberSchoolPeriod(work, term);
      params['periodId'] = term;
    }
    shell.router.replaceQuery(uri.replace(queryParameters: params));
  }

  void open({
    String? record,
    String tab = 'details',
    String? action,
    String? target,
    String? panel,
    String? classId,
  }) {
    if (!active) return;
    final query = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (key, _) => const {
          'modal',
          'modalTarget',
          'modalTab',
          'modalStep',
          'task',
          'taskTarget',
          'taskPanel',
          'taskStep',
        }.contains(key),
      );
    if (data != null && period?['id'] != _selection?['id']) {
      query['periodId'] = period!['id'];
    }
    final entry = action == 'grade-entry' && panel != null;
    if (action != null) query[entry ? 'task' : 'modal'] = action;
    if (target != null) query[entry ? 'taskTarget' : 'modalTarget'] = target;
    if (panel != null) query[entry ? 'taskPanel' : 'modalTab'] = panel;
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'classes',
          classId ?? group,
          'evaluations',
          ?record,
          if (record != null) tab,
        ],
        queryParameters: query.isEmpty ? null : query,
      ),
    );
  }

  void action(String? key, {String? target, String? panel}) {
    open(
      record: id,
      tab: key == 'grade-entry' ? 'grading' : tab,
      action: key,
      target: target,
      panel: panel,
    );
  }

  void export() {
    if (!active || data == null) return;
    downloadCsv('evaluations.csv', [
      ['title', 'subject', 'kind', 'date', 'dueDate'],
      for (final item in matches)
        [
          item.row['title'],
          item.subject,
          item.kind,
          item.date,
          civilDay(item.row['dueAt']),
        ],
    ]);
  }
}
