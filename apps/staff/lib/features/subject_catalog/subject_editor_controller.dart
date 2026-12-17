import 'dart:async';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_service.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'subject_catalog.dart';
import 'subject_catalog_controller.dart';

typedef EditorOptions = ({
  List<CatalogEntry> disciplines,
  Map<String, int> revisions,
});

class SubjectEditorController extends ReadController<EditorOptions> {
  SubjectEditorController(this.page, this.target, this.confirm)
    : super(page.session, page.work);
  final SubjectCatalogController page;
  final SubjectTarget target;
  final Future<bool> Function(BuildContext) confirm;
  SubjectAction get action => target.action;
  bool get creating => action == SubjectAction.create;
  bool get editing => action == SubjectAction.edit;
  bool get deleting =>
      action == SubjectAction.removeModule ||
      action == SubjectAction.remove ||
      action == SubjectAction.removeChapter;
  bool get chapterForm =>
      action == SubjectAction.addChapter || action == SubjectAction.editChapter;
  late final subject = page.subject;
  late final chapter = page.chapter(target.id);
  bool get active => current && page.target == target;
  late final SubjectCatalog catalog = page.data!;
  late final module = creating || chapterForm || editing
      ? null
      : catalog.module(target.id);
  late final _id = chapter?.id ?? module?.id ?? newUuid();
  late final _links = {for (final id in page.classes) id: newUuid()};
  final _draft = LxVar(<String, String>{}, isSensitive: true);
  final _members = LxVar(<String>{}, isSensitive: true);
  final _order = LxVar(<ReportModule>[], isSensitive: true);
  final _busy = LxVar(false);
  final _issue = LxVar<SubjectIssue?>(null);
  late Map<String, String> _initial;
  late Set<String> _assigned;
  late final fields = <String, TextEditingController>{};
  bool _saved = false;
  String _request = newUuid();
  String _suggestion = '';
  bool get busy => _busy.value;
  SubjectIssue? get issue => _issue.value;
  String value(String key) => _draft.value[key]?.trim() ?? '';
  String? optional(String key) => value(key).isEmpty ? null : value(key);
  double? number(String key) => score(value(key));
  int? integer(String key) => int.tryParse(value(key));
  bool get explicit => value('mode') == 'explicit';
  GradeScale? get scale => page.level.policy(work.yearId)?.scale;
  bool selected(CatalogSubject item) => _members.value.contains(item.id);
  List<ReportModule> get order => _order.value;
  bool get dirty =>
      !mapEquals(_initial, _draft.value) ||
      !setEquals(_assigned, _members.value) ||
      !listEquals(catalog.modules, order);
  bool get named =>
      value('name').isNotEmpty &&
      value('short').isNotEmpty &&
      value('short').characters.length <= 32;
  bool get validThreshold {
    if (optional('threshold') == null) return true;
    final v = number('threshold');
    final bounds = scale;
    return v != null &&
        bounds != null &&
        v >= bounds.minimum &&
        v <= bounds.maximum &&
        double.parse(v.toStringAsFixed(bounds.precision)) == v;
  }

  bool get validSubject =>
      named &&
      catalog.category(value('category')) != null &&
      (optional('coefficient') == null || (number('coefficient') ?? 0) > 0);
  bool get validWorkload {
    for (final key in ['weekly', 'minimum', 'maximum']) {
      if (optional(key) != null && (integer(key) ?? 0) <= 0) return false;
    }
    final min = integer('minimum'), max = integer('maximum');
    return min == null || max == null || max >= min;
  }

  bool get validChapter =>
      named &&
      (number('weight') ?? 0) > 0 &&
      (number('order') ?? 0) > 0 &&
      (optional('hours') == null || (number('hours') ?? 0) > 0);
  bool get valid => switch (action) {
    SubjectAction.create => validSubject,
    SubjectAction.edit => validSubject && validWorkload,
    SubjectAction.addChapter || SubjectAction.editChapter => validChapter,
    SubjectAction.remove || SubjectAction.removeChapter => true,
    SubjectAction.createModule || SubjectAction.editModule =>
      named &&
          (integer('order') ?? 0) > 0 &&
          (!explicit || (number('weight') ?? 0) > 0),
    SubjectAction.members ||
    SubjectAction.order ||
    SubjectAction.removeModule => true,
    SubjectAction.settings => validThreshold,
  };
  bool get ready =>
      active && !busy && data != null && (dirty || deleting) && valid;

  @override
  void onInit() {
    final categories = catalog.categories;
    final category =
        categories.where((c) => c.name == 'Scientifique').firstOrNull ??
        categories.firstOrNull;
    final row = module;
    final item = editing ? subject : null;
    final ch = chapter;
    String printNumber(num? value) => value == null ? '' : scoreText(value);
    _initial = {
      'name': item?.name ?? ch?.name ?? row?.name ?? '',
      'short': item?.shortName ?? ch?.shortName ?? row?.shortName ?? '',
      'order': chapterForm
          ? printNumber(ch?.order ?? subject!.chapters.length + 1)
          : '${row?.order ?? catalog.modules.length + 1}',
      'mode': row?.weight == null ? 'subject_coefficients' : 'explicit',
      'weight': printNumber(chapterForm ? ch?.weight ?? 1 : row?.weight),
      'hours': printNumber(ch?.hours),
      'description': ch?.description ?? '',
      'category': item?.categoryId ?? category?.id ?? '',
      'discipline': item?.disciplineId ?? '',
      'color': item?.color ?? 'mint',
      'optional': item?.optional == true ? 'yes' : 'no',
      'module': creating ? target.id ?? '' : item?.moduleId ?? '',
      'coefficient': printNumber(item?.coefficient),
      'weekly': printNumber(item?.weekly),
      'minimum': printNumber(item?.minSpan),
      'maximum': printNumber(item?.maxSpan),
      'threshold': printNumber(catalog.threshold),
    };
    _draft.value = _initial;
    _assigned = {
      if (row != null)
        for (final s in catalog.members(row.id)) s.id,
    };
    _members.value = _assigned;
    _order.value = catalog.modules;
    for (final key in [
      'name',
      'short',
      'order',
      'weight',
      'threshold',
      'coefficient',
      'description',
      'hours',
      'weekly',
      'minimum',
      'maximum',
    ]) {
      fields[key] = own(TextEditingController(text: _initial[key]));
    }
    super.onInit();
    own(page.parent.shell.router.guardExit(_exit));
  }

  @override
  Future<EditorOptions> read(LevitTaskContext task) async {
    if (!creating && !editing) {
      return (
        disciplines: const <CatalogEntry>[],
        revisions: const <String, int>{},
      );
    }
    final refs = await page.service.references(disciplinesKind);
    return (
      disciplines: refs
          .where((e) => e.active || e.id == subject?.disciplineId)
          .toList(),
      revisions: editing
          ? await page.service.revisions(subject!.id)
          : const <String, int>{},
    );
  }

  Future<bool> _exit(Uri next) async {
    if (!active || _saved || next == page.uri) return true;
    if (busy) return false;
    if (!dirty) return true;
    final context = page
        .parent
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && active && !busy;
  }

  void close() {
    if (!busy && active) page.close(refreshList: issue == SubjectIssue.stale);
  }

  void change(String key, String value) {
    if (busy) return;
    final next = {..._draft.value, key: value};
    if (key == 'name' &&
        (creating ||
            action == SubjectAction.createModule ||
            action == SubjectAction.addChapter) &&
        next['short'] == _suggestion) {
      _suggestion = suggestShortName(value);
      fields['short']!.text = _suggestion;
      next['short'] = _suggestion;
    }
    _draft.value = next;
    _changed();
  }

  void member(CatalogSubject item) {
    if (busy) return;
    final ids = {..._members.value};
    if (!ids.remove(item.id)) ids.add(item.id);
    _members.value = ids;
    _changed();
  }

  void reorder(ReportModule item, int index) {
    if (busy || !order.contains(item) || index < 0 || index >= order.length) {
      return;
    }
    _order.value = ([...order]..remove(item))..insert(index, item);
    _changed();
  }

  void _changed() {
    if (issue != null) _request = newUuid();
    if (issue != SubjectIssue.stale) _issue.value = null;
  }

  Json subjectPayload() => {
    if (editing) ...{
      'subjectId': subject!.id,
      'expectedParticipationRevisions': data!.revisions,
      'periodsPerWeek': integer('weekly'),
      'minPeriodSpan': integer('minimum'),
      'maxPeriodSpan': integer('maximum'),
    } else ...{
      'id': _id,
      'classSubjectIdsByClassGroupId': _links,
    },
    'name': canonicalSubject(value('name')),
    'shortName': value('short'),
    'color': value('color'),
    'isOptional': value('optional') == 'yes',
    'categoryId': value('category'),
    if (optional('discipline') != null ||
        editing && data!.disciplines.any((d) => d.id == subject?.disciplineId))
      'disciplineId': optional('discipline'),
    'coefficient': number('coefficient'),
    if (page.configure) ...{
      'reportModuleId': optional('module'),
      'expectedReportConfigurationRevision': catalog.revision,
    },
  };
  Json chapterPayload() => {
    'id': _id,
    'subjectId': subject!.id,
    'name': value('name'),
    'shortName': value('short'),
    'description': optional('description'),
    'progressWeight': number('weight'),
    'sequenceOrder': number('order'),
    'estimatedHours': number('hours'),
  };
  Json reportFields() => switch (action) {
    SubjectAction.createModule || SubjectAction.editModule => {
      'action': 'save',
      'module': {
        'id': _id,
        'name': value('name'),
        'shortName': value('short'),
        'order': integer('order'),
        'weightingMode': value('mode'),
        'explicitWeight': explicit ? number('weight') : null,
      },
    },
    SubjectAction.removeModule => {'action': 'delete', 'moduleId': _id},
    SubjectAction.members => {
      'action': 'assign',
      'moduleId': _id,
      'assignments': [
        for (final s in catalog.subjects)
          if (selected(s) || s.moduleId == _id)
            {'subjectId': s.id, 'moduleId': selected(s) ? _id : null},
      ],
    },
    SubjectAction.order => {
      'action': 'reorder',
      'moduleOrders': [
        for (final (index, item) in order.indexed)
          {'moduleId': item.id, 'order': index + 1},
      ],
    },
    SubjectAction.settings => {'passThreshold': number('threshold')},
    _ => throw StateError('Expected a report action'),
  };
  Future<void> save() async {
    if (!ready || _saved) return;
    await runJoin<void>('subject-write', (task) async {
      if (!ready) return;
      _busy.value = true;
      _issue.value = null;
      try {
        if (creating) {
          await page.service.createSubject(subjectPayload());
        } else if (editing) {
          await page.service.editSubject(subjectPayload());
        } else if (chapterForm) {
          await page.service.saveChapter(chapterPayload());
        } else if (action == SubjectAction.removeChapter) {
          await page.service.removeChapter(chapter!.id);
        } else if (action == SubjectAction.remove) {
          await page.service.removeSubject(subject!.id);
        } else {
          await page.service.configureReport(
            page.reportPayload(reportFields(), _request),
          );
        }
        if (!active || task.isCancelled) return;
        _saved = true;
        if (action == SubjectAction.remove) {
          page.back();
        } else {
          page.close(refreshList: true);
        }
      } catch (error) {
        if (active && !task.isCancelled) _issue.value = issueFor(error);
      } finally {
        if (current) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}
