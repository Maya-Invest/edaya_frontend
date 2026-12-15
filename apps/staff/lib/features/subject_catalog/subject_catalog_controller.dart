import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/grade_levels/grade_level.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_controller.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_service.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'subject_catalog.dart';
import 'subject_service.dart';

enum SubjectAction {
  create('create-subject'),
  edit('edit-subject'),
  remove('delete'),
  addChapter('add-chapter'),
  editChapter('edit-chapter'),
  removeChapter('delete-chapter'),
  createModule('module-create'),
  editModule('module-edit'),
  members('module-members'),
  removeModule('module-delete'),
  order('module-order'),
  settings('report-settings');

  const SubjectAction(this.url);
  final String url;
}

typedef SubjectTarget = ({SubjectAction action, String? id});

enum SubjectIssue { failed, stale, denied, used, invalid }

SubjectIssue issueFor(Object e) {
  if (e is ApiError) {
    if (e.status == 403) return SubjectIssue.denied;
    if (e.body.toString().contains('HAS_DEPENDENCIES')) {
      return SubjectIssue.used;
    }
    if (e.status == 409) return SubjectIssue.stale;
    if (e.status == 422 || e.status == 400) return SubjectIssue.invalid;
  }
  return SubjectIssue.failed;
}

/// Only a canonical class subject tab may be a catalog editor return address.
Uri? teachingReturn(String? value) {
  final target = value == null ? null : Uri.tryParse(value);
  if (target == null ||
      target.hasScheme ||
      target.hasAuthority ||
      target.hasFragment ||
      !target.hasAbsolutePath) {
    return null;
  }
  final p = target.pathSegments;
  if (p.length != 5 ||
      p.first != 'classes' ||
      p[2] != 'teaching' ||
      !const {'progression', 'students', 'logbook'}.contains(p.last)) {
    return null;
  }
  if ([p[1], p[3]].any((id) => !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id))) {
    return null;
  }
  return Uri(
    path: target.path,
    queryParameters: {
      for (final key in ['q', 'rosterAt', 'periodId'])
        if (target.queryParametersAll.containsKey(key))
          key: target.queryParametersAll[key],
    },
  );
}

class SubjectCatalogController extends ReadController<SubjectCatalog>
    with LevitTimeMixin {
  SubjectCatalogController(this.parent, this.level)
    : service = SubjectService(parent.work, level.id),
      super(parent.session, parent.work);
  final GradeLevelsController parent;
  final GradeLevel level;
  final SubjectService service;
  Uri get uri => parent.uri;
  Map<String, String> get query => uri.queryParameters;
  bool get here =>
      current &&
      parent.here &&
      parent.tab == StructureTab.subjects &&
      parent.selected?.id == level.id &&
      session.account?.id == work.account.id &&
      work.member.actor == work.grants.actorId &&
      work.schoolId == work.grants.schoolId &&
      work.can('WORKSPACE_ACCESS');
  @override
  bool get canLoad => here && parent.subjects && service.readable;
  @override
  Future<SubjectCatalog> read(LevitTaskContext task) => service.read();
  bool get manage => here && service.manage;
  bool get configure => here && service.configure;
  bool get inspect => here && service.inspect;
  List<String> get classes => [
    for (final r in parent.data!.classes)
      if (r['gradeLevelId'] == level.id) r['id'] as String,
  ];

  String get _q => query['q'] ?? '';
  late final search = own(TextEditingController(text: _q));
  late final _term = own(LxVar(_q, isSensitive: true));
  final _busy = LxVar(false);
  final _issue = LxVar<SubjectIssue?>(null);
  SubjectIssue? get issue => _issue.value;
  bool get busy => _busy.value;
  late final addFocus = own(FocusNode());
  late final moduleFocus = own(FocusNode());
  late final chapterFocus = own(FocusNode());
  late final subjectFocus = own(FocusNode());
  bool get detail => parent.recordLevelId != null;
  CatalogSubject? get subject =>
      detail ? data?.subject(uri.pathSegments.elementAtOrNull(3)) : null;
  bool get chapters => here && service.manageChapters;
  SubjectChapter? chapter(String? id) =>
      subject?.chapters.where((ch) => ch.id == id).firstOrNull;
  void back() {
    if (!here || busy) return;
    parent.shell.router.replace(
      _address({
        'modal': null,
        'modalTarget': null,
        'modalStep': null,
        'modalTab': null,
      }, path: subjectPath).toString(),
    );
  }

  List<CatalogEntry> get categories => {
    for (final s in data?.subjects ?? const <CatalogSubject>[])
      s.categoryId: ?data?.label(s),
  }.values.toList();
  String? get filter => categories.any((e) => e.id == query['category'])
      ? query['category']
      : null;
  bool get filtered => filter != null || _term.value.trim().isNotEmpty;
  List<ModuleGroup> get groups => data?.groups(_term.value, filter) ?? [];
  int get count => groups.fold<int>(0, (n, g) => n + g.visible.length);
  bool get canMove =>
      configure &&
      !busy &&
      !filtered &&
      (data?.subjects.length ?? 0) > 1 &&
      parent.modal == null;
  SubjectAction? get request =>
      SubjectAction.values.where((v) => v.url == parent.modal).firstOrNull;
  SubjectTarget? get target {
    final selected = request;
    final catalog = data;
    if (selected == null ||
        catalog == null ||
        !here ||
        query['gradeLevel'] != level.id) {
      return null;
    }
    final id = query['modalTarget'];
    final valid = switch (selected) {
      SubjectAction.edit || SubjectAction.remove =>
        manage && subject != null && (id == null || id == subject?.id),
      SubjectAction.addChapter => chapters && subject != null && id == null,
      SubjectAction.editChapter ||
      SubjectAction.removeChapter => chapters && chapter(id) != null,
      SubjectAction.create =>
        manage && (id == null || configure && catalog.module(id) != null),
      SubjectAction.createModule ||
      SubjectAction.settings => configure && id == null,
      SubjectAction.order =>
        configure && id == null && catalog.modules.length > 1,
      SubjectAction.editModule ||
      SubjectAction.members ||
      SubjectAction.removeModule => configure && catalog.module(id) != null,
    };
    return valid ? (action: selected, id: id) : null;
  }

  @override
  void onInit() {
    super.onInit();
    own(
      parent.shell.router.guardExit(
        (next) async => !here || !busy || next == uri,
      ),
    );
    LxWorker.onChangeDistinct(lxComputed(() => _q, isSensitive: true), (value) {
      cancelTimer('q');
      _term.value = value;
      if (search.text != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
  }

  Uri _address(Map<String, String?> updates, {String? path}) {
    final fields = Map<String, dynamic>.of(uri.queryParametersAll);
    for (final change in updates.entries) {
      if (change.value == null) {
        fields.remove(change.key);
      } else {
        fields[change.key] = change.value;
      }
    }
    fields['gradeLevel'] = level.id;
    return uri.replace(path: path, queryParameters: fields);
  }

  void change(String value) {
    _term.value = value;
    if (value.trim().isEmpty) return submit(value);
    debounce('q', const Duration(milliseconds: 240), () => submit(value));
  }

  void submit(String value) {
    _term.value = value;
    cancelTimer('q');
    if (!here || parent.modal != null || busy) return;
    final clean = value.trim();
    if (clean != _q) {
      parent.shell.router.replaceQuery(
        _address({'q': clean.isEmpty ? null : clean}),
      );
    }
  }

  void category(String? id) {
    if (!here || parent.modal != null || busy) return;
    parent.shell.router.replaceQuery(_address({'category': id}));
  }

  void clear() {
    if (!here || busy) return;
    cancelTimer('q');
    _term.value = '';
    search.clear();
    parent.shell.router.replaceQuery(_address({'category': null, 'q': null}));
  }

  void open(SubjectAction action, [String? id]) {
    if (!here || busy || parent.modal != null) return;
    _issue.value = null;
    parent.shell.router.open(
      _address({'modal': action.url, 'modalTarget': id}),
    );
  }

  void view(CatalogSubject item, {bool edit = false}) {
    if (!inspect || edit && !manage || busy || data?.subject(item.id) != item) {
      return;
    }
    final path = Uri(
      pathSegments: [
        '',
        'configuration',
        'structure',
        'subjects',
        item.id,
        'progression',
      ],
    ).path;
    parent.shell.router.open(
      _address({
        'modal': edit ? 'edit-subject' : null,
        'modalTarget': null,
      }, path: path),
    );
  }

  void close({bool refreshList = false}) {
    if (!here || busy) return;
    final destination = teachingReturn(query['fromTeaching']);
    if (detail &&
        destination != null &&
        const {
          SubjectAction.edit,
          SubjectAction.addChapter,
          SubjectAction.editChapter,
          SubjectAction.removeChapter,
        }.contains(request)) {
      parent.shell.router.replace(destination.toString());
      return;
    }
    final focus = detail
        ? (request == SubjectAction.edit ? subjectFocus : chapterFocus)
        : request == SubjectAction.create
        ? addFocus
        : moduleFocus;
    parent.dismiss();
    if (refreshList) unawaited(refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (here && parent.modal == null && focus.context?.mounted == true) {
        focus.requestFocus();
      }
    });
  }

  void reference(ReferenceCatalogKind kind) {
    if (!here || busy || !kind.canRead(work)) return;
    parent.shell.router.open(
      Uri(
        path: kind.categories
            ? '/configuration/other/subject-categories'
            : '/configuration/other/academic-disciplines',
      ),
    );
  }

  Json reportPayload(Json content, String requestId) => {
    ...content,
    'expectedRevision': data!.revision,
    'requestId': requestId,
  };
  Future<void> move(String id, String? destination, {String? before}) async {
    if (!canMove) return;
    final changes = data!.move(id, destination, before: before);
    if (changes.isEmpty) return;
    final request = reportPayload({
      'action': 'assign',
      'assignments': changes,
    }, newUuid());
    await runJoin<void>('move', (task) async {
      if (!canMove) return;
      _busy.value = true;
      _issue.value = null;
      try {
        await service.configureReport(request);
        if (here && !task.isCancelled) await refresh();
      } catch (error) {
        if (here && !task.isCancelled) _issue.value = issueFor(error);
      } finally {
        if (current) _busy.value = false;
      }
    }, metadata: privateTask);
  }

  void step(CatalogSubject item, int offset) {
    final list = data?.members(item.moduleId) ?? [];
    final index = list.indexOf(item);
    if (index < 0 || index + offset < 0 || index + offset >= list.length) {
      return;
    }
    final before = list.elementAtOrNull(offset < 0 ? index - 1 : index + 2);
    unawaited(move(item.id, item.moduleId, before: before?.id));
  }
}
