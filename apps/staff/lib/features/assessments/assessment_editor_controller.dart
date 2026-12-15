import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'assessment.dart';
import 'assessments_controller.dart';

typedef AttachmentFields = ({
  TextEditingController name,
  TextEditingController size,
});
DateTime? assessmentInstant(String day, String time, tz.Location zone) {
  final date = SchoolDates.parse(day);
  if (date == null || !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
    return null;
  }
  final hour = int.parse(time.substring(0, 2)),
      minute = int.parse(time.substring(3));
  final value = tz.TZDateTime(
    zone,
    date.year,
    date.month,
    date.day,
    hour,
    minute,
  );
  return value.day == date.day && value.hour == hour && value.minute == minute
      ? value.toUtc()
      : null;
}

class AssessmentEditorController extends LevitController {
  AssessmentEditorController(this.page, this.catalog, this.mode, this.confirm);
  final AssessmentsController page;
  final ShellDataController catalog;
  final String mode;
  final Future<bool> Function(BuildContext) confirm;
  late final original = page.item;
  late final String id = original?.id ?? 'asm-${newUuid()}';
  late final period = page.data!.period;
  late final _book = own(LxVar(page.data!, isSensitive: true));
  AssessmentBook get book => _book.value;
  bool get creating => mode == 'create';
  bool get attachmentsOnly => mode == 'attach';
  bool get active =>
      !isClosed &&
      page.active &&
      page.modal == mode &&
      page.id == original?.id &&
      page.period?['id'] == period['id'];
  late final _classId = own(LxVar(page.group, isSensitive: true));
  String get group => _classId.value;
  Map<String, String> get classes => {
    ...catalog.classNames,
    page.group: page.data!.group.name,
  };
  late final _kind = own(LxVar(original?.kind ?? 'quiz'));
  late final _subject = own(
    LxVar<String?>(
      original?.row['classSubjectId'] ?? book.available.firstOrNull,
      isSensitive: true,
    ),
  );
  String? get subject => _subject.value;
  String get kind => _kind.value;
  bool get homework => kind == 'homework';
  String get zoneName =>
      page.work.catalog['school']['timeZone'] ??
      page.work.catalog['school']['timezone'] ??
      'UTC';
  late final zone = schoolLocation(zoneName);
  DateTime? _stamp(String field) {
    final instant = DateTime.tryParse(original?.row[field] ?? '');
    return instant == null ? null : tz.TZDateTime.from(instant, zone);
  }

  TextEditingController _field(String text) =>
      own(TextEditingController(text: text));
  late final title = _field(original?.row['title'] ?? '');
  late final description = _field(original?.row['description'] ?? '');
  late final coefficient = _field(
    (original?.row['coefficient'] ?? 1).toString(),
  );
  late final maximum = _field((original?.row['maxScore'] ?? 20).toString());
  late final day = _field(
    _stamp('startsAt') != null
        ? SchoolDates.iso(_stamp('startsAt')!)
        : original?.row['dueAt'] != null
        ? civilDay(original!.row['dueAt'])
        : schoolToday(page.work),
  );
  late final start = _field(
    _stamp('startsAt')?.toString().substring(11, 16) ?? '08:00',
  );
  late final end = _field(
    _stamp('endsAt')?.toString().substring(11, 16) ?? '09:00',
  );
  AttachmentFields _parts(Json? v) =>
      (name: _field(v?['name'] ?? ''), size: _field(v?['size'] ?? ''));
  late final _files = own(
    LxVar(<AttachmentFields>[
      for (final a in original?.attachments ?? <Json>[]) _parts(a),
    ], isSensitive: true),
  );
  List<AttachmentFields> get files => List.unmodifiable(_files.value);
  final _dirty = LxVar(0), _waiting = LxVar(false), _saving = LxVar(false);
  final _error = LxVar<String?>(null);
  bool get loading => _waiting.value;
  bool get busy => _saving.value;
  String? get error => _error.value;
  void change([String? v]) {
    _dirty.value++;
    _error.value = null;
  }

  void add() {
    _files.value = [...files, _parts(null)];
    change();
  }

  void remove(AttachmentFields file) {
    _files.value = [...files]..remove(file);
    change();
  }

  void select(String id) {
    if (book.manages(id)) {
      _subject.value = id;
      change();
    }
  }

  void type(String value) {
    if (creating && assessmentKinds.contains(value)) {
      _kind.value = value;
      change();
    }
  }

  int _generation = 0;
  Future<void> switchClass(String id) async {
    if (!active || busy || !creating || !classes.containsKey(id)) return;
    final generation = ++_generation;
    _waiting.value = true;
    _classId.value = id;
    _subject.value = null;
    change();
    try {
      final next = await AssessmentBook.load(page.work, id, period);
      if (!active || generation != _generation) return;
      _book.value = next;
      _subject.value = next.available.firstOrNull;
    } catch (_) {
      if (active && generation == _generation) _error.value = 'load';
    } finally {
      if (active && generation == _generation) _waiting.value = false;
    }
  }

  num? _positive(String raw) {
    final value = num.tryParse(raw.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && value > 0 ? value : null;
  }

  DateTime? get opening =>
      assessmentInstant(day.text.trim(), start.text.trim(), zone);
  DateTime? get closing =>
      assessmentInstant(day.text.trim(), end.text.trim(), zone);
  String? get issue {
    if (_dirty.value == 0 && creating) return 'new';
    if (files.any(
      (v) => v.name.text.trim().isEmpty || v.size.text.trim().isEmpty,
    )) {
      return 'file';
    }
    if (attachmentsOnly) return null;
    if (title.text.trim().isEmpty) return 'title';
    if (_positive(coefficient.text) == null ||
        _positive(maximum.text) == null) {
      return 'numeric';
    }
    if (SchoolDates.parse(day.text.trim()) == null) return 'date';
    if (!homework &&
        (opening == null || closing == null || !closing!.isAfter(opening!))) {
      return 'time';
    }
    return null;
  }

  bool get ready =>
      active &&
      !loading &&
      !busy &&
      book.group.id == group &&
      subject != null &&
      book.manages(subject!) &&
      (creating || page.canEdit(original!)) &&
      issue == null;
  @override
  void onInit() {
    super.onInit();
    own(
      page.shell.router.guardExit((next) async {
        if (!active) return true;
        if (busy) return false;
        if (_dirty.value == 0) return true;
        final ctx = page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return ctx != null && await confirm(ctx) && active && !busy;
      }),
    );
  }

  void cancel() {
    if (!busy) page.action(null);
  }

  final _created = DateTime.now().toUtc().toIso8601String();
  Future<void> save() async {
    if (!ready) return;
    final api = page.work.client;
    _saving.value = true;
    _error.value = null;
    try {
      final Json data = {
        'classSubjectId': subject,
        'title': title.text.trim(),
        'description': description.text.trim().isEmpty
            ? null
            : description.text.trim(),
        'coefficient': _positive(coefficient.text),
        'maxScore': _positive(maximum.text),
        'attachments': [
          for (final f in files)
            {'name': f.name.text.trim(), 'size': f.size.text.trim()},
        ],
        'dueAt': homework ? day.text.trim() : null,
        'startsAt': homework ? null : opening?.toIso8601String(),
        'endsAt': homework ? null : closing?.toIso8601String(),
        'lessonSessionId': homework ? null : original?.row['lessonSessionId'],
      };
      if (creating) {
        if (data['description'] == null) data.remove('description');
        await api.createAssessment({
          ...data,
          'id': id,
          'classGroupId': group,
          'periodId': period['id'],
          'kind': kind,
          'createdAt': _created,
        });
      } else {
        final latest = await api.getAssessmentEditorContext({
          'classGroupId': group,
          'periodId': period['id'],
        });
        if (!active) return;
        final fresh = rows(
          latest['assessmentsRaw'],
        ).where((r) => r['id'] == id).firstOrNull;
        if (fresh == null || jsonEncode(fresh) != jsonEncode(original!.row)) {
          _error.value = 'stale';
          return;
        }
        if (attachmentsOnly) {
          for (final field in [
            'description',
            'dueAt',
            'startsAt',
            'endsAt',
            'lessonSessionId',
            'coefficient',
            'maxScore',
          ]) {
            data[field] = fresh[field];
          }
        }
        await api.updateAssessment({...data, 'assessmentId': id});
      }
      if (!active) return;
      _dirty.value = 0;
      _saving.value = false;
      // Opening a new ID loads the missing item through the book's route
      // worker. An edit keeps the same ID and needs an explicit refresh.
      final refresh = !creating && group == page.group;
      page.open(record: id, classId: group);
      if (refresh) unawaited(page.refresh());
    } catch (e) {
      if (active) {
        _error.value = e is ApiError && e.status == 403 ? 'denied' : 'save';
      }
    } finally {
      if (!isClosed) _saving.value = false;
    }
  }
}
