import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/features/discipline_catalog/discipline_catalog_controller.dart';
import 'package:edaya_staff/features/discipline_catalog/discipline_catalog_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';

import 'staff_test.dart' show Fixture;

const _url = '/configuration/other/discipline';
const _list = '/core/entities/disciplinary-actions/list';
const _save = '/core/commands/configure-disciplinary-action';
const _delete = '/core/commands/remove-disciplinary-action';
const _entry = {
  'id': 'a',
  'name': 'Distinction',
  'kind': 'reward',
  'schoolId': 'one',
  'description': 'Mention spéciale',
  'shortName': 'D',
};

class _Screen {
  _Screen(this.tester);
  final WidgetTester tester;
  final lifecycle = LevitScopeLifecycleController();
  final fixture = Fixture();
  late StaffRouter router;

  Future<void> open({
    String query = '',
    bool manage = true,
    bool read = true,
    bool narrow = false,
  }) async {
    tester.view.physicalSize = Size(narrow ? 320 : 1200, 800);
    tester.view.devicePixelRatio = 1;
    if (narrow) tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    fixture.extraGrants.addAll([
      'ACADEMIC_CATALOG_READ',
      if (read) 'DISCIPLINE_READ',
      if (manage) 'DISCIPLINE_VALIDATE',
    ]);
    fixture.responses[_list] ??= (_) async => [_entry];
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: fixture.auth,
            initialLocation: '$_url$query',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  DisciplineCatalogController get page => tester
      .element(
        find
            .descendant(
              of: find.byType(DisciplineCatalogPage),
              matching: featureFields,
            )
            .first,
      )
      .levit
      .find<DisciplineCatalogController>();
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'school-wide read is required even with validate and shell access',
    (tester) async {
      final screen = _Screen(tester);
      await screen.open(read: false, query: '?modal=create');
      expect(screen.fixture.paths, isNot(contains(_list)));
      expect(featureFields, findsNothing);
      await screen.close();
    },
  );
  testWidgets(
    'read only search, kind and reset preserve duplicate unrelated keys',
    (tester) async {
      final s = _Screen(tester);
      await s.open(
        manage: false,
        narrow: true,
        query: '?q=sp%C3%A9ciale&kind=reward&ref=1&ref=2',
      );
      expect(s.page.matches.single['id'], 'a');
      expect(find.text('Ajouter'), findsNothing);
      s.page.filter(MeasureKind.sanction);
      await tester.pumpAndSettle();
      expect(s.page.matches, isEmpty);
      s.page.clear();
      await tester.pumpAndSettle();
      expect(s.router.address.query, 'ref=1&ref=2');
      expect(s.page.matches, hasLength(1));
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
  testWidgets(
    'create at 320px validates, suggests and preserves manually entered short name',
    (tester) async {
      final s = _Screen(tester);
      await s.open(narrow: true, query: '?modal=create');
      expect(tester.takeException(), isNull);
      final fields = featureFields;
      expect(fields, findsNWidgets(5));
      await tester.enterText(fields.first, 'Un    nom');
      expect(tester.widget<TextField>(fields.at(1)).controller!.text, 'Un nom');
      await tester.enterText(fields.at(1), 'Conservé');
      await tester.enterText(fields.first, 'Nouveau nom');
      await tester.enterText(fields.at(2), '0');
      final submit = find.text('Enregistrer');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(s.fixture.paths, isNot(contains(_save)));
      await tester.enterText(fields.at(2), '2');
      s.fixture.responses[_save] = (request) async {
        final row = jsonDecode(request.body);
        expect(row['shortName'], 'Conservé');
        expect(row['severity'], 2);
        return {...row as Map<String, dynamic>, 'schoolId': 'one'};
      };
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(s.fixture.paths.where((path) => path == _save), hasLength(1));
      expect(s.router.address.query, isEmpty);
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
  testWidgets('missing target cannot create or remove an action', (
    tester,
  ) async {
    final s = _Screen(tester);
    await s.open(query: '?modal=delete&modalTarget=missing');
    expect(s.page.target, isNull);
    expect(s.fixture.paths, isNot(contains(_delete)));
    expect(find.text('Action introuvable.'), findsOneWidget);
    await s.close();
  });
}
