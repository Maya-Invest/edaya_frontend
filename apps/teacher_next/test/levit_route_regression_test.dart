import 'package:edaya_teacher_next/features/classes/daily_attendance_page.dart';
import 'package:edaya_teacher_next/features/session/roll_call.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'support/teacher_demo.dart';

void main() {
  useTeacherDemo();

  testWidgets(
    'opening a second date for the same class replaces the register',
    (tester) async {
      final router = await startTeacherDemo(tester);
      DailyAttendanceController read() => tester
          .element(find.byType(RollCall))
          .levit
          .find<DailyAttendanceController>();
      router.go('/classes/demo-class-b/attendance?date=2026-11-06');
      await waitFor(tester, find.byType(RollCall));
      final first = read();
      expect(first.date.value, DateTime(2026, 11, 6));
      expect(first.draftId, 'daily-demo-class-b-2026-11-06T00:00:00.000Z');
      router.go('/classes/demo-class-b/attendance?date=2026-11-09');
      await settle(tester);
      expect(
        tester
            .widget<DailyAttendancePage>(find.byType(DailyAttendancePage))
            .initialDate,
        DateTime(2026, 11, 9),
      );
      final second = read();
      expect(second.date.value, DateTime(2026, 11, 9));
      expect(second.draftId, 'daily-demo-class-b-2026-11-09T00:00:00.000Z');
      expect(first.isClosed, isTrue);
    },
  );
}
