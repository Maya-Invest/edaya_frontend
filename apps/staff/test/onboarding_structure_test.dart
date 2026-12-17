import 'dart:convert';
import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:edaya_staff/features/onboarding/structure/onboarding_structure_controller.dart';
import 'package:edaya_staff/features/onboarding/structure/onboarding_structure_step.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

const _catalog = DatasetCatalog(
  id: 'ci',
  version: '1',
  templates: [
    DatasetTemplate(
      id: 'college',
      label: 'Collège',
      description: '',
      gradeLevels: [
        DatasetLevel(
          id: '6eme',
          name: 'Sixième',
          shortLabel: '6ème',
          subjects: [],
        ),
        DatasetLevel(
          id: '5eme',
          name: 'Cinquième',
          shortLabel: '5ème',
          subjects: [],
        ),
      ],
    ),
    DatasetTemplate(
      id: 'lycee',
      label: 'Lycée',
      description: '',
      gradeLevels: [
        DatasetLevel(
          id: '1era',
          name: 'Première littéraire A',
          shortLabel: '1ère A',
          subjects: [],
        ),
      ],
    ),
  ],
);
const _grade = LevelInput(gradeLevelId: '6eme', classCount: 2, capacity: 35);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  setUpAll(() async {
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in fonts) {
      final loader = FontLoader(family['family']);
      for (final face in family['fonts']) {
        loader.addFont(rootBundle.load(face['asset']));
      }
      await loader.load();
    }
  });
  test(
    'structure validates every selected active level and rejects duplicate or unknown identifiers',
    () {
      bool valid(
        List<LevelInput> levels, [
        List<String> templates = const ['college'],
      ]) => OnboardingStructureController.valid(_catalog, templates, levels);
      expect(valid([_grade]), isTrue);
      expect(valid([]), isFalse);
      expect(valid([_grade], []), isFalse);
      expect(valid([_grade], ['college', 'unknown']), isFalse);
      expect(valid([_grade], ['college', 'college']), isFalse);
      expect(valid([_grade], ['lycee']), isFalse);
      expect(valid([_grade, _grade]), isFalse);
      expect(
        valid([
          _grade,
          const LevelInput(gradeLevelId: '5eme', classCount: 0, capacity: 0),
        ]),
        isTrue,
      );
      for (final invalid in const [
        LevelInput(gradeLevelId: '6eme', classCount: -1, capacity: 30),
        LevelInput(gradeLevelId: '6eme', classCount: 0, capacity: 30),
        LevelInput(gradeLevelId: '6eme', classCount: 1, capacity: 0),
        LevelInput(
          gradeLevelId: '6eme',
          classCount: 1,
          capacity: 1,
          classNamingMode: 'bad',
        ),
      ]) {
        expect(valid([invalid]), isFalse);
      }
    },
  );
  for (final narrow in [false, true]) {
    testWidgets(
      'structure persists templates, class previews and capacity, narrow=$narrow',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(narrow ? 320 : 960, 820);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        if (narrow) {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        var templates = <String>[];
        var levels = <LevelInput>[];
        var next = 0, back = 0;
        final app = LevitScopeLifecycleController();
        await tester.pumpWidget(
          LScope(
            lifecycle: app,
            child: MaterialApp(
              theme: edayaWebTheme(dark: narrow),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(Desk.group),
                  child: OnboardingStructureStep(
                    catalog: _catalog,
                    templates: const ['college'],
                    levels: const [_grade],
                    onChanged: (t, l) {
                      templates = t;
                      levels = l;
                    },
                    onContinue: () => next++,
                    onBack: () => back++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder key(String key) => find.byKey(ValueKey(key));
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        expect(find.text('6ème 1, 6ème 2'), findsOneWidget);
        final c = tester
            .element(find.text('Sixième'))
            .levit
            .find<OnboardingStructureController>();
        await tap(key('alphabetical-6eme'));
        expect(find.text('6ème A, 6ème B'), findsOneWidget);
        await tap(key('template-lycee'));
        expect(templates, ['college', 'lycee']);
        expect(levels.map((x) => x.gradeLevelId), ['6eme', '5eme', '1era']);
        expect(levels.first.capacity, 35);
        expect(levels.last.capacity, 30);
        await tap(key('add-1era'));
        expect(c.classCount, 3);
        expect(c.levelCount, 2);
        await tap(key('template-college'));
        expect(levels.single.gradeLevelId, '1era');
        await tester.enterText(key('capacity-1era'), '');
        await tester.pumpAndSettle();
        expect(c.ready, isFalse);
        await tap(key('structure-continue'));
        expect(next, 0);
        await tester.enterText(key('capacity-1era'), '42');
        await tester.pumpAndSettle();
        expect(c.ready, isTrue);
        expect(levels.single.capacity, 42);
        await tap(key('remove-1era'));
        expect(c.ready, isFalse);
        expect(find.byType(TextFormField), findsOneWidget);
        expect(key('alphabetical-1era'), findsNothing);
        await tester.enterText(key('capacity-1era'), '47');
        await tester.pumpAndSettle();
        for (var i = 0; i < 11; i++) {
          await tap(key('add-1era'));
        }
        expect(levels.single.capacity, 47);
        expect(levels.single.classCount, 10);
        expect(find.textContaining('1ère A 10'), findsOneWidget);
        await tap(find.text('Back'));
        await tap(key('structure-continue'));
        expect(next, 1);
        expect(back, 1);
        await tester.pumpWidget(const SizedBox.shrink());
        await closeScopeLifecycleInTest(
          app,
          pump: tester.pump,
          runAsync: tester.runAsync,
        );
        expect(c.isClosed, isTrue);
      },
    );
  }
}
