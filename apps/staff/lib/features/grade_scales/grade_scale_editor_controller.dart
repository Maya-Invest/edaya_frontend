import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'grade_scale.dart';
import 'grade_scales_controller.dart';

enum ScaleIssue { stale, used, legacy, invalid, denied, failed }

enum ScaleValidation { missing, metadata, shortName, interval }

class GradeScaleEditorController extends LevitController with LevitTasksMixin {
  GradeScaleEditorController(this.page, this.target, this.discard);
  final GradeScalesController page;
  final ScaleTarget target;
  final Future<bool> Function(BuildContext) discard;
  GradeScale? get scale => target.scale;
  GradeInterval? get interval => target.interval;
  ScaleAction get action => target.action;
  bool get current =>
      !isClosed && !isClosing && page.here && page.target == target;
  bool get fixedMinimum => action.metadata
      ? scale?.intervals.isNotEmpty == true
      : scale!.anchored(interval);
  late final _id = scale?.id ?? newUuid();
  late final _intervalId = interval?.id ?? newUuid();
  final fields = <String, TextEditingController>{};
  late final focus = own(
    FocusScopeNode(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop),
  );
  late final Map<String, String> _original;
  final _values = LxVar(<String, String>{}, isSensitive: true);
  final _truncate = LxVar(false);
  final _saving = LxVar(false);
  final _issue = LxVar<ScaleIssue?>(null);
  bool get truncate => _truncate.value;
  bool get saving => _saving.value;
  ScaleIssue? get issue => _issue.value;
  bool _committed = false;
  String? _last;
  String _requestId = '';
  String _suggestion = '';
  bool get dirty =>
      !action.deleting &&
      (truncate != (scale?.truncate ?? false) ||
          _original.entries.any((e) => e.value != fields[e.key]!.text));

  @override
  void onInit() {
    super.onInit();
    _original = action.deleting
        ? {}
        : action.metadata
        ? {
            'name': scale?.name ?? '',
            'shortName': scale == null
                ? ''
                : scale!.shortName.isEmpty
                ? scale!.name
                : scale!.shortName,
            'description': scale?.description ?? '',
            'min': scoreText(scale?.minimum ?? 0),
            'max': scoreText(scale?.maximum ?? 20),
            'precision': (scale?.precision ?? 2).toString(),
          }
        : {
            'code': interval?.letter ?? '',
            'label': interval?.label ?? '',
            'min': interval != null
                ? scoreText(interval!.minimum)
                : fixedMinimum
                ? scoreText(scale!.minimum)
                : '',
          };
    _truncate.value = scale?.truncate ?? false;
    for (final initial in _original.entries) {
      fields[initial.key] = own(TextEditingController(text: initial.value));
    }
    _values.value = _original;
    own(page.shell.router.guardExit(_exit));
  }

  Future<bool> _exit(Uri next) async {
    final router = page.shell.router;
    if (_committed || !current || next == router.address) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await discard(context) && current && !saving;
  }

  void change(String key, String value) {
    if (saving || !current) return;
    if (key == 'name' && action == ScaleAction.create) {
      final short = fields['shortName']!;
      final next = suggestShortName(value);
      if (short.text.isEmpty || short.text == _suggestion) short.text = next;
      _suggestion = next;
    }
    _values.value = fields.map((key, field) => MapEntry(key, field.text));
    if (issue != ScaleIssue.stale) _issue.value = null;
  }

  void round(bool? value) {
    if (value != null && !saving) _truncate.value = value;
  }

  ScaleValidation? get invalid {
    if (action.deleting) return null;
    final values = _values.value;
    final min = score(values['min']!);
    if (action.metadata) {
      if (values['name']!.trim().isEmpty) return ScaleValidation.missing;
      if (values['shortName']!.trim().characters.length > 32) {
        return ScaleValidation.shortName;
      }
      final max = score(values['max']!);
      final precision = int.tryParse(values['precision']!.trim());
      if (min == null ||
          max == null ||
          precision == null ||
          !validBounds(min, max, precision) ||
          fixedMinimum && min != scale!.minimum ||
          scale?.intervals.any((row) => row.minimum >= max) == true) {
        return ScaleValidation.metadata;
      }
    } else {
      if (values['code']!.trim().isEmpty || values['label']!.trim().isEmpty) {
        return ScaleValidation.missing;
      }
      if (min == null ||
          !scale!.validInterval(interval, values['code']!, min)) {
        return ScaleValidation.interval;
      }
    }
    return null;
  }

  bool get ready =>
      !saving &&
      !_committed &&
      issue != ScaleIssue.stale &&
      invalid == null &&
      current;
  Json _command() {
    final values = _values.value.map((k, v) => MapEntry(k, v.trim()));
    return {
      'id': _id,
      'expectedRevision': scale?.revision ?? 0,
      'action': switch (action) {
        ScaleAction.create || ScaleAction.edit => 'metadata',
        ScaleAction.delete => 'delete',
        ScaleAction.deleteInterval => 'remove-interval',
        _ => 'interval',
      },
      if (action.metadata)
        'metadata': {
          'name': values['name'],
          if (values['shortName']!.isNotEmpty) 'shortName': values['shortName'],
          'description': values['description']!.isEmpty
              ? null
              : values['description'],
          'minScore': score(values['min']!),
          'maxScore': score(values['max']!),
          'decimalPlaces': int.parse(values['precision']!),
          'roundingMode': truncate ? 'truncate' : 'nearest',
        }
      else if (action == ScaleAction.deleteInterval)
        'intervalId': _intervalId
      else if (!action.deleting)
        'interval': {
          'id': _intervalId,
          'letter': values['code'],
          'interpretation': values['label'],
          'minScore': score(values['min']!),
        },
    };
  }

  void close() {
    if (current && !saving) page.dismiss();
  }

  Future<void> submit() async {
    if (!ready) return;
    final command = _command();
    final snapshot = jsonEncode(command);
    if (_last != snapshot) {
      _requestId = newUuid();
      _last = snapshot;
    }
    command['requestId'] = _requestId;
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('scale', (task) async {
      try {
        final row = await page.work.client.configureGradeScale(command);
        if (!current || task.isCancelled) return;
        final saved = GradeScale(row);
        if (saved.id != _id || saved.schoolId != page.work.schoolId) {
          throw const FormatException('Mismatched scale');
        }
        _committed = true;
        page.committed(target, saved);
      } catch (error) {
        if (!current || task.isCancelled) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => ScaleIssue.denied,
          ApiError(
            body: {
              'code': 'GRADE_SCALE_REVISION_CONFLICT' || 'GRADE_SCALE_REQUIRED',
            },
          ) =>
            ScaleIssue.stale,
          ApiError(
            body: {
              'code':
                  'GRADE_SCALE_IN_USE' ||
                  'GRADE_SCALE_INCOMPLETE' ||
                  'BASE_INTERVAL_REQUIRED',
            },
          ) =>
            ScaleIssue.used,
          ApiError(body: {'code': 'GRADE_SCALE_CONVERSION_REQUIRED'}) =>
            ScaleIssue.legacy,
          ApiError(status: 400 || 409 || 422) => ScaleIssue.invalid,
          _ => ScaleIssue.failed,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(page.session.restore());
        }
      } finally {
        if (!isClosed && !isClosing) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
