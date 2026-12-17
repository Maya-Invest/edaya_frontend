import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:edaya_teacher_v2/features/classes/daily_attendance_page.dart';
import 'package:edaya_teacher_v2/features/session/roll_call.dart';
import 'package:edaya_teacher_v2/features/context/teacher_context_controller.dart';
import 'package:edaya_teacher_v2/features/offline/teacher_outbox_controller.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:timezone/timezone.dart' as tz;

import 'integration/support/prototype_widget_test_harness.dart';

class _Teacher extends LevitController implements TeacherContextController {
  @override
  Future<void> onClose() async {
    await super.onClose();
  }

  @override
  final assignedClasses = LxVar<List<AssignedClass>>([]);
  @override
  tz.TZDateTime schoolTime(DateTime instant) =>
      tz.TZDateTime.from(instant, tz.UTC);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    ApiBaseUrlConfig.configure(appDefaultUrl: 'http://localhost:19998');
    await ApiBaseUrlConfig.load();
    await AppSettingsController.preload();
    LevitFlutter.ensureInitialized();
    await initializeDateFormatting('fr_FR');
  });

  testWidgets(
    'opening a second date for the same class replaces the register',
    (tester) async {
      final h = PrototypeWidgetTestHarness()..bootstrap(authenticated: true);
      await tester.pumpWidget(h.buildApp());
      await tester.pumpAndSettle();
      h.scope.put<TeacherContextController>(() => _Teacher());
      h.scope.put<SchoolClientFactory>(
        () =>
            () => throw StateError('offline'),
      );
      h.scope.put<TeacherOutboxStore>(() => InMemoryTeacherOutboxStore());
      h.scope.put<TeacherOutboxController>(
        () => TeacherOutboxController(
          outboxStore: h.scope.find<TeacherOutboxStore>(),
          schoolClient: h.scope.find<SchoolClientFactory>(),
        ),
      );
      h.router.go('/classes/abc/attendance?date=2026-12-01');
      await tester.pumpAndSettle();
      DailyAttendanceController read() => tester
          .element(find.byType(RollCall))
          .levit
          .find<DailyAttendanceController>();
      final first = read();
      expect(first.date.value, DateTime(2026, 12, 1));
      expect(first.draftId, 'daily-abc-2026-12-01T00:00:00.000Z');
      h.router.go('/classes/abc/attendance?date=2026-12-02');
      await tester.pumpAndSettle();
      final page = tester.widget<DailyAttendancePage>(
        find.byType(DailyAttendancePage),
      );
      expect(page.initialDate, DateTime(2026, 12, 2));
      final second = read();
      expect(second.date.value, DateTime(2026, 12, 2));
      expect(second.draftId, 'daily-abc-2026-12-02T00:00:00.000Z');
      expect(first.isClosed, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
