import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'incidents_controller.dart';

typedef IncidentChoices = ({
  List<Json> students,
  Map<String, String> sanctions,
});

class IncidentEditorController extends ReadController<IncidentChoices>
    with LevitTimeMixin {
  IncidentEditorController(this.page, this.mode)
    : super(page.session, page.work);
  final IncidentsController page;
  final String mode;
  late final origin = page.uri;
  late final event = page.record;
  late final selected = page.profile?.data;
  bool get resolve => mode == 'resolve';
  bool get edit => mode == 'edit';
  bool get active =>
      current && page.active && page.uri == origin && page.action == mode;
  late final title = own(
    TextEditingController(text: edit ? summary(event!) : ''),
  );
  late final description = own(
    TextEditingController(text: edit ? event!['description'] : null),
  );
  late final date = own(
    TextEditingController(
      text: edit ? incidentDate(event!) : schoolToday(work),
    ),
  );
  late final resolution = own(
    TextEditingController(text: event?['resolutionNotes']),
  );
  late final lessonSearch = own(TextEditingController());
  final _kind = LxVar('minor_infraction'),
      _student = LxVar<String?>(null, isSensitive: true),
      _lesson = LxVar<String?>(null, isSensitive: true);
  final _busy = LxVar(false),
      _dirty = LxVar(false),
      _recorded = LxVar(false),
      _failed = LxVar(false),
      _invalid = LxVar(false);
  final _drafts = LxVar<List<Json>>([], isSensitive: true);
  final _lessons = LxVar<Map<String, String>>({}, isSensitive: true);
  final _lessonBusy = LxVar(false), _lessonFailed = LxVar(false);
  final _cursor = LxVar<String?>(null, isSensitive: true);
  final notes = <String, TextEditingController>{},
      starts = <String, TextEditingController>{},
      ends = <String, TextEditingController>{},
      sanctionNotes = <String, TextEditingController>{};
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get invalid => _invalid.value;
  bool get recorded => _recorded.value;
  bool get locked => busy || recorded;
  bool get lessonsBusy => _lessonBusy.value;
  bool get lessonsFailed => _lessonFailed.value;
  bool get more => _cursor.value != null;
  Map<String, String> get lessons => _lessons.value;
  String? get lesson => _lesson.value;
  String get kind => _kind.value;
  String? get student => _student.value;
  Json? get person =>
      selected ?? data?.students.where((p) => p['id'] == student).firstOrNull;
  String? get group => edit ? event!['classGroupId'] : (person?['classId']);
  List<Json> get drafts => _drafts.value;
  bool _done = false;
  String? _createdAt;
  final incidentId = newUuid();
  int _generation = 0;
  bool get canAdd => page.can('DISCIPLINE_CREATE');
  bool canEdit(Json d) =>
      d['id'] == null ? canAdd : page.can('DISCIPLINE_MANAGE');
  @override
  void onInit() {
    _student.value = selected?['id'];
    if (edit) {
      _lesson.value = event?['lessonSessionId'];
      _kind.value = event!['kind'];
    }
    super.onInit();
    final router = page.shell.router;
    final start = origin;
    own(
      router.guardExit((next) async {
        if (!active || _done || next == start) return true;
        if (busy) return false;
        if (!_dirty.value && !recorded) return true;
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
    if (edit && group != null) unawaited(loadLessons());
  }

  @override
  Future<IncidentChoices> read(LevitTaskContext task) async {
    final students = <Json>[];
    if (selected == null && !edit && canAdd) {
      var offset = 0;
      while (active) {
        final result = await work.client.getStudentDirectory({
          'offset': offset,
          'limit': 100,
        }, abortTrigger: task.cancelled);
        final pageRows = rows(result['rows']);
        students.addAll(
          pageRows.where(
            (s) =>
                (s['schoolId'] == null || s['schoolId'] == work.schoolId) &&
                work.forStudent('DISCIPLINE_CREATE', s['id'], s['classId']),
          ),
        );
        offset += pageRows.length;
        if (pageRows.isEmpty || offset >= result['total']) break;
      }
    }
    final actions = resolve
        ? await work.client.disciplinaryActions.listAll({
            'schoolId': work.schoolId,
          })
        : <Json>[];
    if (resolve && active && drafts.isEmpty) {
      for (final link in participants(event!)) {
        _add(link);
      }
      if (drafts.isEmpty && canAdd) _add(null);
    }
    return (
      students: students,
      sanctions: {
        for (final a in actions)
          if (a['schoolId'] == work.schoolId && a['kind'] == 'sanction')
            a['id'] as String: a['name'] as String,
      },
    );
  }

  void change(String value) {
    if (locked) return;
    _dirty.value = true;
    _invalid.value = false;
  }

  void chooseStudent(String? v) {
    if (locked ||
        selected != null ||
        edit ||
        !data!.students.any((p) => p['id'] == v)) {
      return;
    }
    final prior = group;
    _student.value = v;
    change('');
    if (group != prior) {
      _generation++;
      _lesson.value = null;
      _lessons.value = {};
      _cursor.value = null;
      lessonSearch.clear();
      if (group != null) unawaited(loadLessons());
    }
  }

  void chooseKind(String? v) {
    if (!locked && incidentKinds.contains(v)) {
      _kind.value = v!;
      change('');
    }
  }

  void chooseLesson(String? v) {
    if (!locked && (v == null || lessons.containsKey(v))) {
      _lesson.value = v;
      change('');
    }
  }

  void query(String value) {
    _generation++;
    debounce('lessons', const Duration(milliseconds: 220), () => loadLessons());
  }

  Future<void> loadLessons({bool append = false}) async {
    if (!active || group == null) return;
    final generation = ++_generation;
    _lessonBusy.value = true;
    _lessonFailed.value = false;
    try {
      final result = await work.client.getIncidentLessonOptions({
        'classGroupId': group,
        if (lessonSearch.text.trim().isNotEmpty) 'q': lessonSearch.text.trim(),
        if (append) 'cursor': _cursor.value,
        if (!append) 'selectedId': ?lesson,
      });
      if (!active || generation != _generation) return;
      _cursor.value = result['nextCursor'];
      _lessons.value = {
        if (append) ...lessons,
        for (final option in <Json>[
          if (result['selected'] != null) result['selected'],
          ...rows(result['items']),
        ])
          option['id'] as String: [
            option['displayLabel'],
            option['startsAt'],
          ].whereType<String>().join(' · '),
      };
    } catch (_) {
      if (active && generation == _generation) _lessonFailed.value = true;
    } finally {
      if (active && generation == _generation) _lessonBusy.value = false;
    }
  }

  void _add(Json? link) {
    final String key = link?['id'] ?? newUuid();
    _drafts.value = [
      ...drafts,
      {...?link, 'key': key, 'role': link?['role'] ?? 'subject'},
    ];
    notes[key] = own(TextEditingController(text: link?['notes']));
    sanctionNotes[key] = own(TextEditingController());
    starts[key] = own(TextEditingController());
    ends[key] = own(TextEditingController());
  }

  List<Json> options(Json row) => data!.students
      .where(
        (p) => !drafts.any(
          (d) => d['key'] != row['key'] && d['studentId'] == p['id'],
        ),
      )
      .toList();
  void add() {
    if (active && !locked && canAdd) {
      _add(null);
      change('');
    }
  }

  void remove(Json row) {
    if (!locked && row['id'] == null) {
      _drafts.value = drafts.where((r) => r != row).toList();
      change('');
    }
  }

  void update(Json row, String field, String? value) {
    if (!active || locked || !drafts.contains(row)) return;
    if (field != 'sanction' && !canEdit(row)) return;
    if (field == 'studentId' &&
        (row['id'] != null || !options(row).any((p) => p['id'] == value))) {
      return;
    }
    if (field == 'role' && !eventRoles.contains(value)) return;
    if (field == 'sanction' &&
        value != null &&
        !data!.sanctions.containsKey(value)) {
      return;
    }
    _drafts.value = [
      for (final d in drafts)
        if (d == row) {...row, field: value} else d,
    ];
    change('');
  }

  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
  String? _date(String v, String language) =>
      SchoolDates.parse(SchoolDates.input(v, language))?.toIso8601String();
  Json? outcomes(String language) {
    final sanctions = <Json>[], links = <Json>[];
    final now = DateTime.now().toUtc().toIso8601String();
    if (drafts.isEmpty) return null;
    for (final row in drafts) {
      final id = row['studentId'], key = row['key'];
      if (id == null ||
          links.any((l) => l['studentId'] == id) ||
          row['id'] == null && !canAdd) {
        return null;
      }
      links.add({
        'id': row['id'] ?? 'involv-${page.id}-$id',
        'studentId': id,
        'role': row['role'],
        'notes': _optional(notes[key]!.text),
        'createdAt': now,
      });
      if (row['sanction'] == null) continue;
      final start = _date(starts[key]!.text, language),
          end = _date(ends[key]!.text, language);
      if (start == null && starts[key]!.text.trim().isNotEmpty ||
          end == null && ends[key]!.text.trim().isNotEmpty ||
          start != null && end != null && start.compareTo(end) > 0) {
        return null;
      }
      sanctions.add({
        'id': 'sda-${page.id}-$id-${sanctions.length}',
        'studentId': id,
        'disciplinaryActionId': row['sanction'],
        'startsAt': ?start,
        'endsAt': ?end,
        'notes': _optional(sanctionNotes[key]!.text),
        'createdAt': now,
      });
    }
    return {
      'incidentId': page.id,
      'resolutionNotes': ?_optional(resolution.text),
      'involvedStudents': links,
      if (sanctions.isNotEmpty) 'sanctions': sanctions,
    };
  }

  void cancel() {
    if (active && !busy) page.close();
  }

  Future<void> save(String language) async {
    if (!active || busy || _done || data == null) return;
    final iso = SchoolDates.input(date.text, language);
    final decision = resolve ? outcomes(language) : null;
    _invalid.value = resolve
        ? decision == null
        : title.text.trim().isEmpty ||
              description.text.trim().isEmpty ||
              SchoolDates.parse(iso) == null ||
              !edit &&
                  (person == null ||
                      !work.forStudent('DISCIPLINE_CREATE', student!, group));
    if (invalid) return;
    _busy.value = true;
    _failed.value = false;
    final api = work.client;
    final fields = {
      'title': title.text.trim(),
      'description': description.text.trim(),
      'kind': kind,
      'date': iso,
      'lessonSessionId': lesson,
    };
    try {
      if (resolve) {
        await api.resolveIncidentWithOutcomes(decision!);
      } else if (edit) {
        await api.updateIncident({'incidentId': page.id, ...fields});
      } else {
        final now = _createdAt ??= DateTime.now().toUtc().toIso8601String();
        if (!recorded) {
          await api.recordIncident({
            'id': incidentId,
            'schoolId': work.schoolId,
            'classGroupId': group,
            ...fields,
            'createdAt': now,
          });
          if (!active) return;
          _recorded.value = true;
        }
        await api.addStudentInvolvement({
          'id': 'involv-$incidentId-$student',
          'incidentId': incidentId,
          'studentId': student,
          'role': 'subject',
          'notes': null,
          'createdAt': now,
        });
      }
      if (active) {
        _done = true;
        page.saved(resolve || edit ? page.id : incidentId);
      }
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
