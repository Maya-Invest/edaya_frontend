import 'package:edaya_api_client/edaya_api_client.dart'
    show GeneratedSchoolClientQueries;
import 'package:edaya_shared/edaya_shared.dart';

import '../context/teacher_context_controller.dart';

typedef HomeRegister = ({String id, String label, bool done});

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
