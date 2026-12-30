import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:edaya_guardian_next/features/scolarite/results_page.dart';
import 'package:edaya_guardian_next/features/scolarite/period_results_controller.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';

import 'integration/support/prototype_widget_test_harness.dart';
import 'integration/support/pump_prototype_page.dart';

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
    'opening a second period on the results route replaces the selection',
    (tester) async {
      final h = PrototypeWidgetTestHarness()..bootstrap(authenticated: true);
      await pumpPrototypeRoute(
        tester,
        h,
        location: '/scolarite/notes?period=t1',
      );
      await tester.pumpAndSettle();
      PeriodResultsController read() => tester
          .element(find.byType(MobilePage))
          .levit
          .find<PeriodResultsController>();
      final first = read();
      expect(first.selectedPeriod.value, 't1');
      await first.select('t2');
      h.router.go('/scolarite/notes?period=t1&notice=refresh');
      await tester.pumpAndSettle();
      expect(read(), same(first));
      expect(read().selectedPeriod.value, 't2');
      await first.select('t1');
      h.router.go('/scolarite/notes?period=t2');
      await tester.pumpAndSettle();
      final page = tester.widget<ResultsPage>(find.byType(ResultsPage));
      expect(page.period, 't2');
      final second = read();
      expect(second.selectedPeriod.value, 't2');
      expect(first.isClosed, isTrue);
      h.router.go('/scolarite/notes?period=t1');
      await tester.pumpAndSettle();
      expect(second.isClosed, isTrue);
      expect(read().selectedPeriod.value, 't1');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
