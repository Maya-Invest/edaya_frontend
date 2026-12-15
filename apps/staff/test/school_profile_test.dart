import 'dart:async';
import 'dart:convert';

import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/features/school_profile/school_fields_controller.dart';
import 'package:edaya_staff/features/school_profile/school_profile_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';

import 'staff_test.dart' show Fixture;

const _get = '/core/entities/schools/one';
const _save = '/core/commands/update-school-configuration';
const _school = <String, dynamic>{
  'id': 'one',
  'name': 'École A',
  'shortName': 'École A',
  'issuingName': 'École A',
  'financeCurrency': 'XOF',
  'timeZone': 'Africa/Abidjan',
};
const _path = '/configuration/school?from=a&from=b&modal=identity';

Future<StaffRouter> _open(
  WidgetTester tester,
  Fixture f, {
  double width = 1150,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 760);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  final lifecycle = LevitScopeLifecycleController();
  late StaffRouter router;
  await tester.pumpWidget(
    LScope(
      lifecycle: lifecycle,
      configure: (scope) {
        configureStaff(scope, createAuth: f.auth, initialLocation: _path);
        router = scope.find<StaffRouter>();
      },
      child: const StaffApp(),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  return router;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('matches the 11 Svelte CSV headers, quoting and short-name fallback', () {
    expect(
      ProfileSection.values.expand((s) => s.fields).join(','),
      'name,shortName,issuingName,postalAddress,phone,email,schoolCode,city,country,timeZone,financeCurrency',
    );
    expect(
      csvText([
        ['é', 'one, two', 'a"b', 'a\nb', null],
      ]),
      'é,"one, two","a""b","a\nb",',
    );
    expect(shortName('École privée — Sud'), 'Sud');
    expect(shortName('École privée - Est'), 'Est');
    expect(shortName('École privée'), 'École');
    expect(schoolFieldIssue('financeCurrency', 'xof'), isNull);
    expect(schoolFieldIssue('financeCurrency', '12B'), FieldIssue.currency);
    expect(schoolFieldIssue('email', 'a@'), FieldIssue.email);
    expect(schoolFieldIssue('timeZone', '  '), FieldIssue.missing);
  });
  testWidgets('denied editor deep link issues no school request', (
    tester,
  ) async {
    final f = Fixture();
    await _open(tester, f);
    expect(f.paths, isNot(contains(_get)));
    expect(find.text('Accès refusé'), findsOneWidget);
  });
  testWidgets(
    'read only at 320 px and 200% has plain facts and no editable fields',
    (tester) async {
      final f = Fixture()
        ..extraGrants.add('SCHOOL_STRUCTURE_READ')
        ..responses[_get] = (_) async => _school;
      await _open(tester, f, width: 320, scale: 2);
      expect(find.text('Nom complet et nom court'), findsOneWidget);
      expect(find.text('École A'), findsOneWidget);
      expect(featureFields, findsNothing);
      expect(find.text('Modifier'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'wrong school fails closed and retry saves the selected section once',
    (tester) async {
      final pending = Completer<void>();
      final f = Fixture()
        ..extraGrants.add('SCHOOL_LIFECYCLE_MANAGE')
        ..responses[_get] = (_) async => {..._school, 'id': 'other'};
      final router = await _open(tester, f);
      expect(featureFields, findsNothing);
      f.responses[_get] = (_) async => _school;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      final field = featureFields.first;
      await tester.enterText(field, '  ');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Ce champ est obligatoire.'), findsOneWidget);
      expect(f.paths, isNot(contains(_save)));
      await tester.enterText(field, '  École B  ');
      f.responses[_save] = (request) async {
        expect(jsonDecode(request.body), {
          'schoolId': 'one',
          'name': 'École B',
          'shortName': 'École A',
        });
        await pending.future;
        return {..._school, 'name': 'École B'};
      };
      await tester.tap(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pump();
      expect(router.address.path, '/configuration/school');
      pending.complete();
      await tester.pumpAndSettle();
      expect(f.paths.where((s) => s == _save), hasLength(1));
      expect(router.address.toString(), '/configuration/school?from=a&from=b');
      expect(featureFields, findsNothing);
      expect(find.text('École B'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
