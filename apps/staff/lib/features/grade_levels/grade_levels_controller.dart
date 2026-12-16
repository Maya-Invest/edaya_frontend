import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'grade_level.dart';
import 'grade_level_links.dart';

enum LevelAction {
  create('create-level'),
  edit('edit-level'),
  delete('delete-level');

  const LevelAction(this.key);
  final String key;
}

typedef LevelTarget = ({LevelAction action, GradeLevel? level});

class GradeLevelsController extends ReadController<LevelCatalog>
    with LevitTimeMixin {
  GradeLevelsController(this.shell, {this.recordLevelId})
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String? recordLevelId;
  Uri get uri => shell.router.address;
  bool get here => current && uri.path.startsWith('/configuration/structure/');
  @override
  bool get canLoad => WorkspaceLink.structure.allows(work.can);
  bool school(String permission) =>
      work.scopes(permission).whereType<SchoolGrantScope>().isNotEmpty;
  bool get configure => school('SCHOOL_CONFIGURE');
  bool gradeAccess(String? id) => work
      .scopes('REPORT_CARD_CONFIGURE')
      .any(
        (s) => switch (s) {
          SchoolGrantScope() => true,
          AllGrantScope(:final grain) => grain == GrantGrain.gradeLevel,
          GradeLevelGrantScope(:final gradeLevelId) => gradeLevelId == id,
          _ => false,
        },
      );
  bool get canListScales => [
    'REPORT_CARD_CONFIGURE',
    'GRADE_SCALE_CONFIGURE',
    'GRADE_READ',
  ].any(school);
  StructureTab get tab =>
      StructureTab.values
          .where((t) => uri.path == t.path || uri.path.startsWith('${t.path}/'))
          .firstOrNull ??
      StructureTab.details;
  bool get subjects => [
    'ACADEMIC_CATALOG_READ',
    'ACADEMIC_CATALOG_MANAGE',
    'REPORT_CARD_CONFIGURE',
  ].any(work.can);
  bool get classes =>
      ['SCHOOL_STRUCTURE_READ', 'SCHOOL_CONFIGURE'].any(work.can);
  List<StructureTab> get tabs => [
    StructureTab.details,
    if (subjects) StructureTab.subjects,
    if (classes) StructureTab.classes,
  ];
  List<GradeLevel> get levels => data?.levels ?? const [];
  void returnToClasses() {
    if (here && classes) {
      shell.router.open(Uri(path: StructureTab.classes.path));
    }
  }

  String? get classId =>
      tab == StructureTab.classes && uri.pathSegments.length > 3
      ? uri.pathSegments[3]
      : null;
  String? get _requested {
    if (classId != null) {
      return data?.classes
          .where((row) => row['id'] == classId)
          .firstOrNull?['gradeLevelId'];
    }
    return recordLevelId ?? uri.queryParameters['gradeLevel'];
  }

  GradeLevel? get selected =>
      levels.where((g) => g.id == _requested).firstOrNull ??
      (classId == null && recordLevelId == null ? levels.firstOrNull : null);
  int count(GradeLevel level) =>
      data?.classes.where((c) => c['gradeLevelId'] == level.id).length ?? 0;
  String get _query => uri.queryParameters['levelQ'] ?? '';
  late final search = own(TextEditingController(text: _query));
  late final _term = own(LxVar(_query, isSensitive: true));
  List<GradeLevel> get matches {
    final q = _term.value.trim().toLowerCase();
    return levels
        .where((l) => '${l.name} ${l.cycle}'.toLowerCase().contains(q))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (
      value,
    ) {
      cancelTimer('search');
      _term.value = value;
      if (search.text != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
    LxWorker.onChangeDistinct(
      lxComputed(() => (uri, data), isSensitive: true),
      (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (here && data != null) _canonicalize();
        });
      },
    );
    LxWorker.onChangeDistinct(
      lxComputed(
        () => (selected?.id, tab, data != null, action),
        isSensitive: true,
      ),
      (_) {
        _live.value = null;
        _refreshFailed.value = false;
        _retrying.value = false;
        if (action == null) unawaited(refreshPolicy());
      },
    );
  }

  @override
  Future<LevelCatalog> read(LevitTaskContext task) async {
    final query = {'schoolId': work.schoolId};
    final results = await Future.wait([
      work.client.gradeLevels.listAll(query),
      work.yearId == null
          ? Future.value(<Json>[])
          : work.client.classGroups.listAll({
              ...query,
              'academicYearId': work.yearId,
            }),
    ]);
    final grades = results.first;
    final groups = results.last;
    final ids = <String>{};
    final parsed = grades.map(GradeLevel.new).toList()
      ..sort(GradeLevel.compare);
    if (parsed.any((l) => l.schoolId != work.schoolId || !ids.add(l.id)) ||
        groups.any(
          (c) =>
              c['schoolId'] != work.schoolId ||
              c['academicYearId'] != work.yearId,
        )) {
      throw const FormatException('Invalid school structure');
    }
    return (levels: parsed, classes: groups);
  }

  String? get modal => uri.queryParameters['modal'];
  LevelAction? get action =>
      LevelAction.values.where((a) => a.key == modal).firstOrNull;
  bool get canEdit =>
      selected != null && (configure || gradeAccess(selected!.id));
  bool get canDelete => selected != null && configure && count(selected!) == 0;
  LevelTarget? get target {
    if (data == null || !here) return null;
    if (action == LevelAction.create && configure) {
      return (action: LevelAction.create, level: null);
    }
    if (tab != StructureTab.details ||
        selected == null ||
        _requested != selected!.id) {
      return null;
    }
    if (action == LevelAction.edit && canEdit ||
        action == LevelAction.delete && canDelete) {
      return (action: action!, level: selected);
    }
    return null;
  }

  void _canonicalize() {
    if (classId != null && selected == null) return;
    final fields = Map<String, dynamic>.of(uri.queryParametersAll);
    var path = uri.path;
    if (tab == StructureTab.subjects && !subjects ||
        tab == StructureTab.classes && !classes) {
      shell.router.replace(
        selected == null
            ? detailsPath
            : structureAddress(
                uri,
                selected!.id,
                StructureTab.details,
              ).toString(),
      );
      return;
    }
    if (modal == 'level-grading') fields['modal'] = LevelAction.edit.key;
    if (action == LevelAction.edit ||
        action == LevelAction.delete ||
        modal == 'level-grading') {
      path = detailsPath;
    }
    if (selected != null &&
        action != LevelAction.create &&
        uri.queryParameters['gradeLevel'] != selected!.id) {
      // Never turn a stale destructive URL into an action on the first grade.
      if (_requested != null &&
          _requested != selected!.id &&
          (action != null || modal == 'level-grading')) {
        fields.remove('modal');
        fields.remove('modalStep');
      }
      fields['gradeLevel'] = selected!.id;
    }
    if (path == uri.path &&
        fields['gradeLevel'] is! String &&
        fields['modal'] is! String) {
      return;
    }
    shell.router.replace(
      uri.replace(path: path, queryParameters: fields).toString(),
    );
  }

  void type(String text) {
    _term.value = text;
    if (text.trim().isEmpty) return submit(text);
    debounce('search', const Duration(milliseconds: 250), () => submit(text));
  }

  void submit(String text) {
    cancelTimer('search');
    if (!here || modal != null) return;
    _term.value = text;
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('levelQ');
    if (text.trim().isNotEmpty) fields['levelQ'] = text.trim();
    if (text.trim() != _query) {
      shell.router.replaceQuery(uri.replace(queryParameters: fields));
    }
  }

  void select(GradeLevel? level, [StructureTab? destination]) {
    if (level == null ||
        !here ||
        !levels.contains(level) ||
        !tabs.contains(destination ?? tab)) {
      return;
    }
    cancelTimer('search');
    shell.router.open(structureAddress(uri, level.id, destination ?? tab));
  }

  void open(LevelAction requested) {
    if (!here || modal == 'account-profile' || data == null) return;
    if (!switch (requested) {
      LevelAction.create => configure,
      LevelAction.edit => canEdit,
      LevelAction.delete => canDelete,
    }) {
      return;
    }
    cancelTimer('search');
    shell.router.open(
      uri.replace(
        queryParameters: {
          ...(Map<String, dynamic>.of(uri.queryParametersAll)
            ..remove('modalStep')),
          'modal': requested.key,
        },
      ),
    );
  }

  void dismiss({String? savedId, bool reload = false}) {
    if (!here) return;
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalStep')
      ..remove('modalTarget')
      ..remove('modalTab');
    if (savedId != null) fields['gradeLevel'] = savedId;
    if (reload && action == LevelAction.delete) fields.remove('gradeLevel');
    shell.router.replaceQuery(uri.replace(queryParameters: fields));
    if (reload) unawaited(refresh());
  }

  final _live = LxVar<GradeLevel?>(null, isSensitive: true);
  final _refreshFailed = LxVar(false);
  final _retrying = LxVar(false);
  bool get retrying => _retrying.value;
  bool get refreshFailed => _refreshFailed.value;
  LevelPolicy? get policy =>
      (_live.value?.id == selected?.id ? _live.value : selected)?.policy(
        work.yearId,
      );
  Future<GradeLevel> fetchLevel(String id) async {
    final level = GradeLevel(await work.client.gradeLevels.get(id));
    if (level.id != id || level.schoolId != work.schoolId) {
      throw const FormatException('Mismatched grade');
    }
    return level;
  }

  Future<void> refreshPolicy({bool retryFailed = false}) async {
    cancelTimer('policy');
    final level = selected;
    if (!here || level == null || tab != StructureTab.details || retrying) {
      return;
    }
    final failed = policy;
    if (retryFailed && (failed?.status != 'failed' || !gradeAccess(level.id))) {
      return;
    }
    bool valid() =>
        here && selected?.id == level.id && tab == StructureTab.details;
    _refreshFailed.value = false;
    _retrying.value = retryFailed;
    await runLatestOrNull<void>('policy', (task) async {
      try {
        if (retryFailed) {
          await work.client.retryGrading({
            'gradeLevelId': level.id,
            'academicYearId': work.yearId,
            'expectedRevision': failed!.revision,
            'requestId': newUuid(),
          });
          if (task.isCancelled || !valid()) return;
        }
        final fresh = await fetchLevel(level.id);
        if (task.isCancelled || !valid()) return;
        _live.value = fresh;
        if (policy?.status == 'updating') {
          debounce(
            'policy',
            const Duration(seconds: 5),
            () => unawaited(refreshPolicy()),
          );
        }
      } catch (error) {
        if (task.isCancelled || !valid()) return;
        _refreshFailed.value = true;
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
      } finally {
        if (!task.isCancelled && valid()) _retrying.value = false;
      }
    }, metadata: privateTask);
  }
}
