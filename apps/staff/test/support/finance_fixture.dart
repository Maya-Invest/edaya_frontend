import 'package:edaya_shared/passwordless.dart' show AppLocalizations;
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'structure_fixture.dart';

abstract class FinanceFixture<T extends LevitController>
    extends StructureFixture {
  FinanceFixture({required super.grants});
  late final T list;
  Widget buildPage(Workspace work);
  Future<void> open(
    WidgetTester tester,
    String url, {
    bool narrow = false,
  }) async {
    if (narrow) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    final data = work()
      ..catalog['school'] = {'id': 'one', 'financeCurrency': 'USD'};
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session = scope.put(() => StructureSession(data));
          router = scope.put(
            () => StaffRouter(session, Scaffold(body: buildPage(data)), url),
          );
          scope.put(() => AppShellController(session, router, data));
        },
        child: Builder(
          builder: (_) => MaterialApp.router(
            routerConfig: router.router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: edayaWebTheme(dark: narrow),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    list = tester.element(find.byType(DeskPage).first).levit.find<T>();
  }

  @override
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
    expect(list.isClosed, isTrue);
  }
}
