import 'dart:collection';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_calendar_controller.dart';

class CalendarEditorController extends LevitController {
  CalendarEditorController(this.calendar)
    : initial = calendar.action == 'edit' ? calendar.target : null;
  final SchoolCalendarController calendar;
  final SchoolEventGroup? initial;
  late final title = own(TextEditingController(text: initial?.title));
  late final description = own(
    TextEditingController(text: initial?.description),
  );
  late final location = own(
    TextEditingController(text: initial?.primary['location']),
  );
  late final start = own(TextEditingController(text: initial?.date ?? today));
  late final end = own(TextEditingController(text: initial?.end ?? today));
  late final startTime = own(
    TextEditingController(text: initial?.primary['startTime']),
  );
  late final endTime = own(
    TextEditingController(text: initial?.primary['endTime']),
  );
  late final _kind = own(LxVar(initial?.type ?? 'holiday'));
  late final _blocks = own(LxVar(initial?.blocks ?? true));
  late final _scoped = own(LxVar(initial != null && !initial!.school));
  late final _selected = own(
    LxVar(<String>{
      if (initial != null && !initial!.school)
        for (final r in initial!.records) r['scopeId'] as String,
    }, isSensitive: true),
  );
  final _busy = LxVar(false), _error = LxVar<String?>(null);
  bool get active =>
      !isClosed &&
      calendar.manage &&
      (initial == null
          ? calendar.action == 'create'
          : calendar.action == 'edit' && initial == calendar.target);
  String get yearStart => calendar.work.year!['startDate'].split('T').first;
  String get yearEnd => calendar.work.year!['endDate'].split('T').first;
  String get today {
    final date = schoolToday(calendar.work);
    return date.compareTo(yearStart) < 0
        ? yearStart
        : date.compareTo(yearEnd) > 0
        ? yearEnd
        : date;
  }

  String get kind => _kind.value;
  bool get blocks => kind != 'ceremony' && _blocks.value;
  bool get scoped => _scoped.value;
  bool get grade => initial?.grade == true;
  Set<String> get selected => _selected.value;
  bool get busy => _busy.value;
  String? get error => _error.value;
  Map<String, String> get classes => {
    for (final id in selected) id: id,
    ...calendar.classes,
  };
  void choose(String value) {
    if (busy || !calendarKinds.containsKey(value)) return;
    _kind.value = value;
    _blocks.value = value != 'ceremony';
  }

  void block(bool? value) {
    if (!busy) _blocks.value = value == true;
  }

  void limit(bool? value) {
    if (!busy && !grade) _scoped.value = value == true;
  }

  void toggle(String id) {
    if (busy || grade || !scoped || !classes.containsKey(id)) return;
    _selected.value = selected.contains(id)
        ? ({...selected}..remove(id))
        : {...selected, id};
  }

  void cancel() {
    if (!busy && active) {
      if (_committed) {
        calendar.saved();
      } else {
        calendar.close();
      }
    }
  }

  final _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
  String? _text(TextEditingController field) =>
      field.text.trim().isEmpty ? null : field.text.trim();
  Json? _validate(String language) {
    final from = SchoolDates.input(start.text, language);
    final to = end.text.trim().isEmpty
        ? from
        : SchoolDates.input(end.text, language);
    final a = _text(startTime), b = _text(endTime);
    _error.value = switch (true) {
      _ when title.text.trim().isEmpty => 'title',
      _
          when SchoolDates.parse(from) == null ||
              SchoolDates.parse(to) == null ||
              from.compareTo(to) > 0 ||
              from.compareTo(yearStart) < 0 ||
              to.compareTo(yearEnd) > 0 =>
        'date',
      _
          when a != null && !_time.hasMatch(a) ||
              b != null &&
                  (a == null ||
                      !_time.hasMatch(b) ||
                      from == to && a.compareTo(b) >= 0) =>
        'time',
      _ when scoped && selected.isEmpty => 'scope',
      _ => null,
    };
    if (error != null) return null;
    return {
      'schoolId': calendar.work.schoolId,
      'academicYearId': calendar.work.yearId,
      'title': title.text.trim(),
      'description': _text(description),
      'location': _text(location),
      'startDate': from,
      'endDate': to,
      'startTime': a,
      'endTime': b,
      'kind': calendarKinds[kind],
      'isNonSchoolDay': blocks,
    };
  }

  // Each linked class has a Rust entity. Keep confirmed changes so a later
  // failed write can be retried without allocating duplicate event ids.
  bool _committed = false;
  final _ids = <String?, String>{};
  late final _existing = LinkedHashMap<String?, Json>.fromEntries([
    for (final r in initial?.records ?? const <Json>[])
      MapEntry(r['scopeId'], r),
  ]);
  Future<void> save(String language) async {
    if (!active || busy) return;
    final values = _validate(language);
    if (values == null) return;
    _busy.value = true;
    final api = calendar.work.client;
    final targets = <String?>{if (scoped) ...selected else null};
    try {
      for (final key in targets) {
        if (!active) return;
        final previousKey = _existing.containsKey(key)
            ? key
            : _existing.isNotEmpty && (!scoped || _existing.containsKey(null))
            ? _existing.keys.first
            : key;
        final old = _existing[previousKey];
        final id = old?['id'] ?? _ids.putIfAbsent(key, newUuid);
        final payload = {
          ...values,
          'id': id,
          'scopeKind': grade
              ? 'grade_level'
              : key == null
              ? 'school'
              : 'class_group',
          'scopeId': key,
          'createdAt':
              old?['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
        };
        if (old == null) {
          await api.createCalendarEvent(payload);
        } else {
          if (payload.entries.every((e) => old[e.key] == e.value)) continue;
          await api.calendarEvents.save(payload);
        }
        _committed = true;
        _existing.remove(previousKey);
        _existing[key] = payload;
      }
      final removed = <String>[
        for (final e in _existing.entries)
          if (!targets.contains(e.key)) e.value['id'],
      ];
      if (removed.isNotEmpty && active) {
        await api.calendarEvents.batchDelete(ids: removed);
      }
      if (active) calendar.saved();
    } catch (_) {
      if (active) _error.value = 'save';
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}
