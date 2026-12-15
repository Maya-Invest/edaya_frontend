import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_level.dart';
import 'grade_levels_controller.dart';

enum LevelIssue { denied, used, stale, invalid, failed }

typedef LevelSetup = ({LevelPolicy? policy, List<GradeScale> scales});
typedef _Details = ({String name, String shortName, String cycle, int? order});

class GradeLevelEditorController extends ReadController<LevelSetup> {
  GradeLevelEditorController(this.page, this.target, this.discard)
    : super(page.session, page.work);
  final GradeLevelsController page;
  final LevelTarget target;
  final Future<bool> Function(BuildContext) discard;
  GradeLevel? get level => target.level;
  bool get deleting => target.action == LevelAction.delete;
  bool get editable => page.configure && !deleting;
  bool get grading => page.gradeAccess(level?.id) && !deleting;
  bool get currentYear {
    final year = work.year;
    if (year == null || year['status'] != 'published') return false;
    final String today;
    try {
      today = schoolToday(work);
    } catch (_) {
      return false;
    }
    final start = (year['startDate'] as String? ?? '').split('T').first;
    final end = (year['endDate'] as String? ?? '').split('T').first;
    return SchoolDates.ordered(start, today) && SchoolDates.ordered(today, end);
  }

  String get year => work.year?['label'] ?? work.year?['name'] ?? '';
  bool get chooseScale => grading && currentYear && page.canListScales;
  late final _id = level?.id ?? 'gl-${newUuid()}';
  final fields = <String, TextEditingController>{};
  final _values = LxVar(<String, String>{}, isSensitive: true);
  late _Details _saved;
  _Details get _details {
    String value(String key) => _values.value[key]!.trim();
    return (
      name: value('name'),
      shortName: value('shortName'),
      cycle: value('cycle'),
      order: int.tryParse(value('order')),
    );
  }

  final _scale = LxVar<GradeScale?>(null, isSensitive: true);
  GradeScale? get scale => _scale.value;
  final _partial = LxVar(false);
  bool get partial => _partial.value;
  final _saving = LxVar(false);
  bool get saving => _saving.value;
  final _issue = LxVar<LevelIssue?>(null);
  LevelIssue? get issue => _issue.value;
  String _suggestion = '';
  bool _done = false;
  String? _request;
  bool _reviewed = false;

  bool get active => current && page.here && page.target == target;
  bool get detailsChanged => editable && _details != _saved;
  bool get gradingChanged =>
      grading && scale != null && scale!.id != data?.policy?.scale.id;
  bool get dirty => detailsChanged || gradingChanged;
  bool get confirming =>
      _reviewed &&
      page.uri.queryParameters['modalStep'] == 'confirm' &&
      gradingChanged;
  bool get validDetails =>
      _details.name.isNotEmpty &&
      _details.shortName.isNotEmpty &&
      (_details.order ?? 0) > 0 &&
      _details.shortName.characters.length <= 32;
  bool get ready =>
      active &&
      !saving &&
      data != null &&
      (deleting ||
          dirty &&
              validDetails &&
              (!gradingChanged ||
                  chooseScale && scale!.minimum == 0 && scale!.maximum > 0));

  @override
  void onInit() {
    final max = page.levels.fold<int>(
      0,
      (last, level) => level.order > last ? level.order : last,
    );
    _values.value = {
      'name': level?.name ?? '',
      'shortName': level?.shortName ?? '',
      'cycle': level?.cycle ?? '',
      'order': '${level?.order ?? max + 1}',
    };
    _saved = _details;
    for (final entry in _values.value.entries) {
      fields[entry.key] = own(TextEditingController(text: entry.value));
    }
    own(page.shell.router.guardExit(_exit));
    super.onInit();
  }

  @override
  Future<LevelSetup> read(LevitTaskContext task) async {
    final fresh = level == null || !grading
        ? level
        : await page.fetchLevel(_id);
    final policy = fresh?.policy(work.yearId);
    final scales = <GradeScale>[];
    if (chooseScale) {
      final raw = await work.client.gradeScales.listAll({
        'schoolId': work.schoolId,
      });
      final seen = <String>{};
      for (final row in raw) {
        final item = GradeScale(row);
        if (item.schoolId != work.schoolId || !seen.add(item.id)) {
          throw const FormatException('Scale scope mismatch');
        }
        if (item.continuous &&
            item.intervals.isNotEmpty &&
            item.minimum == 0 &&
            item.maximum > 0) {
          scales.add(item);
        }
      }
    }
    task.throwIfCancelled();
    if (active) {
      _scale.value = scales.where((s) => s.id == policy?.scale.id).firstOrNull;
    }
    return (policy: policy, scales: scales);
  }

  Future<bool> _exit(Uri next) async {
    if (_done || !active || next == page.uri) return true;
    if (saving) return false;
    Uri base(Uri uri) => uri.replace(
      queryParameters: Map<String, dynamic>.of(uri.queryParametersAll)
        ..remove('modalStep'),
    );
    if (base(next) == base(page.uri) || !dirty) return true;
    final context = page
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    final leave =
        context != null && await discard(context) && active && !saving;
    if (leave && partial && next.path == page.uri.path) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (page.here && page.action == null) unawaited(page.refresh());
      });
    }
    return leave;
  }

  void change(String key, String text) {
    if (!active || saving || !editable) return;
    if (level == null && key == 'name') {
      final field = fields['shortName']!;
      final next = suggestShortName(text);
      if (field.text.isEmpty || field.text == _suggestion) field.text = next;
      _suggestion = next;
    }
    _values.value = fields.map((key, value) => MapEntry(key, value.text));
    _issue.value = null;
  }

  void cycle(String text) {
    fields['cycle']!.text = text;
    change('cycle', text);
  }

  void select(GradeScale? value) {
    if (!active ||
        !chooseScale ||
        saving ||
        (value != null && !data!.scales.contains(value))) {
      return;
    }
    _scale.value = value;
    _request = null;
    _issue.value = null;
  }

  void close() {
    if (active && !saving) page.dismiss();
  }

  void review(bool value) {
    if (!active || saving || value && !ready) return;
    _reviewed = value;
    final fields = Map<String, dynamic>.of(page.uri.queryParametersAll)
      ..remove('modalStep');
    if (value) fields['modalStep'] = 'confirm';
    page.shell.router.replaceQuery(page.uri.replace(queryParameters: fields));
  }

  Future<void> save() async {
    if (!ready) return;
    if (gradingChanged && !confirming) return review(true);
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('save', (task) async {
      bool valid() => active && !task.isCancelled;
      try {
        if (deleting) {
          await work.client.gradeLevels.delete(id: _id);
        } else {
          if (detailsChanged) {
            final row = _details;
            final Json payload = {
              'id': _id,
              'schoolId': work.schoolId,
              'name': row.name,
              'shortName': row.shortName,
              'order': row.order,
              'cycle': row.cycle.isEmpty ? null : row.cycle,
            };
            await work.client.configureGradeLevel(payload);
            if (!valid()) return;
            _saved = row;
            _partial.value = gradingChanged;
          }
          if (gradingChanged) {
            if (!chooseScale) throw const FormatException('Year changed');
            await work.client.configureGrading({
              'gradeLevelId': _id,
              'academicYearId': work.yearId,
              'scaleId': scale!.id,
              'expectedScaleRevision': scale!.revision,
              'expectedRevision': data!.policy?.revision ?? 0,
              'confirmed': true,
              'requestId': _request ??= newUuid(),
            });
          }
        }
        if (!valid()) return;
        _done = true;
        page.dismiss(savedId: deleting ? null : _id, reload: true);
      } catch (error) {
        if (!valid()) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => LevelIssue.denied,
          ApiError(
            body: {
              'code': 'GRADE_LEVEL_HAS_SUBJECTS' || 'GRADE_LEVEL_HAS_CLASSES',
            },
          ) =>
            LevelIssue.used,
          ApiError(status: 409) => LevelIssue.stale,
          ApiError(status: 400 || 422) => LevelIssue.invalid,
          _ => LevelIssue.failed,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
      } finally {
        if (current) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
