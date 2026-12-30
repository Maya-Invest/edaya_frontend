import 'package:levit_flutter/utilities.dart';
import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' show ApiError;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;

import '../calendar/teacher_session.dart';

/// One visible Home workspace. Keep its last confirmed day while revalidating.
class HomeTimetableController extends LevitController with LevitTimeMixin {
  HomeTimetableController({
    required this.read,
    required this.schoolNow,
    this.classId,
  });

  final Future<List<TeacherSession>> Function(PlanningDateRange) read;
  final tz.TZDateTime Function() schoolNow;

  /// Every class of the teacher unless one is named.
  final String? classId;
  static const pollInterval = Duration(minutes: 1);
  static const _readTimeout = Duration(seconds: 90);
  final _today = LxVar<LxStatus<List<TeacherSession>>>(
    LxWaiting(),
    isSensitive: true,
  );
  late final entries = lxComputed(
    () => _today.value.lastValue,
    isSensitive: true,
  );

  /// Stays set while the next poll is under way, so its note does not blink.
  late final failed = lxComputed(() => _today.value.hasError);
  late final _clock = own(LxVar(schoolNow()));
  late final clock = _clock.asReadable;
  bool _visible = false;
  int _generation = 0;
  Future<void>? _pending;

  List<TeacherSession> get preview => homeLessonPreview(
    entries.value ?? const [],
    now: clock.value,
    schoolTime: (t) => tz.TZDateTime.from(t, clock.value.location),
    classIds: [
      ?classId,
      if (classId == null)
        for (final lesson in entries.value ?? const <TeacherSession>[])
          lesson.classGroupId,
    ],
  );

  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    cancelTimer('poll');
    cancelTimer('boundary');
    if (!visible) {
      // A request made before Home was covered must not replace a newer read on resume.
      _generation++;
      _pending = null;
      return;
    }
    unawaited(refresh());
    startInterval('poll', pollInterval, (_) => unawaited(refresh()));
  }

  Future<void> refresh() {
    if (!_visible || isClosed) return Future.value();
    final now = schoolNow();
    if (!isSameCalendarDay(now, clock.value)) {
      _generation++;
      _pending = null;
      _today.value = LxWaiting();
    }
    _clock.value = now;
    _scheduleBoundary();
    final pending = _pending;
    if (pending != null) return pending;
    final generation = ++_generation;
    return _pending = _readDay(now, generation).whenComplete(() {
      if (!isClosed && generation == _generation) _pending = null;
    });
  }

  Future<void> _readDay(tz.TZDateTime now, int generation) async {
    final start = tz.TZDateTime(now.location, now.year, now.month, now.day);
    final end = tz.TZDateTime(now.location, now.year, now.month, now.day + 1);
    String dateKey(DateTime time) =>
        time.toUtc().toIso8601String().substring(0, 10);
    try {
      final rows = await read(
        PlanningDateRange(
          startDate: dateKey(start),
          endDate: dateKey(end.subtract(const Duration(microseconds: 1))),
        ),
      ).timeout(_readTimeout);
      if (isClosed || generation != _generation) return;
      _today.value = LxSuccess(rows);
    } on Object catch (error, stack) {
      if (isClosed || generation != _generation) return;
      final denied =
          error is ApiError && (error.status == 401 || error.status == 403);
      _today.value = denied
          ? LxError(error, stack)
          : LxError.fromPrevious(error, stack, _today.value);
    }
    final current = schoolNow();
    if (!isSameCalendarDay(now, current)) {
      if (_visible) unawaited(refresh());
      return;
    }
    _clock.value = current;
    _scheduleBoundary();
  }

  // The clock advances at known lesson boundaries even if a read is still pending.
  void _scheduleBoundary() {
    cancelTimer('boundary');
    if (!_visible || isClosed) return;
    final now = clock.value;
    var next = tz.TZDateTime(now.location, now.year, now.month, now.day + 1);
    for (final lesson in entries.value ?? const <TeacherSession>[]) {
      for (final at in [lesson.startsAt, lesson.endsAt]) {
        if (at.isAfter(now) && at.isBefore(next)) {
          next = tz.TZDateTime.from(at, now.location);
        }
      }
    }
    debounce(
      'boundary',
      next.difference(now) + const Duration(milliseconds: 10),
      () {
        final current = schoolNow();
        if (!isSameCalendarDay(current, clock.value)) {
          unawaited(refresh());
        } else {
          _clock.value = current;
          _scheduleBoundary();
        }
      },
    );
  }

  @override
  Future<void> onClose() async {
    _generation++;
    _visible = false;
    cancelTimer('poll');
    cancelTimer('boundary');
    await super.onClose();
  }
}
