import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart'
    show GeneratedSchoolClientQueries;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'package:timezone/timezone.dart' as tz;

import '../context/teacher_context_controller.dart';

typedef HomeRegister = ({String id, String label, bool done});

class HomeRegistersController extends LevitController
    with LevitTimeMixin, LevitAppLifecycleMixin, WorkspaceBound {
  HomeRegistersController({required this.schoolNow, required this.read});
  final tz.TZDateTime Function() schoolNow;
  final Future<List<HomeRegister>> Function(DateTime) read;
  final _status = LxVar<LxStatus<List<HomeRegister>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final status = _status.asReadable;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(refresh());
  }

  @override
  void onAppResumed() => unawaited(refresh());

  Future<void> refresh() async {
    if (workspaceExpired) return;
    final generation = ++_generation;
    final now = schoolNow();
    final midnight = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + 1,
    );
    debounce(
      'midnight',
      midnight.difference(now) + const Duration(milliseconds: 50),
      () => unawaited(refresh()),
    );
    _status.value = LxWaiting();
    try {
      final rows = await read(now);
      if (!workspaceExpired && generation == _generation) {
        _status.value = LxSuccess(rows);
      }
    } catch (error, stack) {
      if (!workspaceExpired && generation == _generation) {
        _status.value = LxError(error, stack);
      }
    }
  }
}

Future<List<HomeRegister>> readHomeRegisters(
  SchoolClientFactory factory,
  List<AssignedClass> homerooms,
  DateTime day,
) async {
  if (homerooms.isEmpty) return const [];
  final api = factory();
  final result = <HomeRegister>[];
  for (final c in homerooms) {
    final call = await api.getTeacherDailyAttendanceStatus({
      'classGroupId': c.id,
      'date': day.toIso8601String().substring(0, 10),
    });
    result.add((id: c.id, label: c.label, done: call['submitted'] == true));
  }
  return result;
}
