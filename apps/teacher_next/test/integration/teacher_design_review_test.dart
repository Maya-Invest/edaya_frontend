@Tags(['design-review'])
library;

import 'dart:io';

import 'package:edaya_shared/edaya_shared.dart' show RouteErrorPage;
import 'package:flutter_test/flutter_test.dart';

import '../support/teacher_demo.dart';
import 'support/design_review_capture.dart';
import 'support/design_review_config.dart';
import 'support/design_review_environment.dart';
import 'support/design_review_index.dart';
import 'support/integration_test_lifecycle.dart';

/// Every screen of the offline demo, for a designer to look through.
const _pages = [
  ('01-home', 'Home', '/home'),
  ('02-calendar', 'Calendar', '/calendar'),
  ('02b-past-lessons', 'Past lessons', '/calendar?tab=history'),
  ('03-roll-call', 'Roll call', '/session/demo-math-a-lesson-1'),
  ('04-logbook', 'Logbook', '/session/demo-math-a-lesson-1?tab=logbook'),
  ('05-class', 'Class', '/classes/demo-class-c'),
  ('05b-pupil', 'Student', '/classes/demo-class-c/student/demo-c-pupil-1'),
  ('05c-register', 'Day register', '/classes/demo-class-b/attendance'),
  ('06-curriculum', 'Curriculum', '/progress'),
  ('07-incidents', 'Incidents', '/incidents'),
  ('07b-incident', 'Incident', '/incidents/demo-class-b/demo-incident'),
  ('08-marks', 'Marks', '/evaluations'),
  ('08b-averages', 'Averages', '/evaluations?view=average'),
  ('08c-mark-sheet', 'Mark sheet', '/evaluations?assessment=demo-c-symetrie'),
  ('08d-new', 'New assessment', '/evaluations/create'),
  ('09-reports', 'Report cards', '/report-cards'),
  ('10-feedback', 'Family feedback', '/evaluations/avis'),
  ('10b-result', 'Feedback result', '/evaluations/avis/demo-math-feedback'),
  ('11-inbox', 'Messages', '/inbox'),
  ('11b-conversation', 'Conversation', '/inbox/conversation/demo-thread-b'),
  ('12-account', 'Account', '/account'),
  ('12b-profile', 'Profile', '/account/profile'),
];

void main() {
  useTeacherDemo();
  setUpAll(configureDesignReviewEnvironment);
  tearDownAll(resetDesignReviewEnvironment);

  final locale = designReviewLocaleSlug();
  final scale = designReviewTextScale();
  final factors = [
    for (final factor in DesignReviewFormFactor.values)
      if (scale == 1 || factor == DesignReviewFormFactor.phone) factor,
  ];
  final output = teacherPrototypeDesignReviewOutputDirectory();
  final shots = <DesignReviewShot>[];

  for (final factor in factors) {
    testWidgets(
      'captures every screen on ${factor.slug}',
      (tester) async {
        // The accessibility checks read the semantics.
        final semantics = tester.ensureSemantics();
        final size = designReviewLogicalSize(factor);
        final router = await startTeacherDemo(
          tester,
          language: locale,
          scale: scale,
          dark: designReviewTheme() == 'dark',
          size: size,
          key: designReviewRootKey,
        );
        for (final (slug, title, path) in _pages) {
          router.go(path);
          await settle(tester, 14);
          expect(find.byType(RouteErrorPage), findsNothing, reason: path);
          await captureDesignReviewShot(
            tester,
            designReviewShotFile(
              output,
              formFactor: factor.slug,
              locale: locale,
              slug: slug,
            ),
            logicalSize: size,
          );
          shots.add(
            DesignReviewShot(
              relativePath: '${factor.slug}-$locale/$slug.png',
              title: title,
              description: path,
            ),
          );
        }
        semantics.dispose();
        if (factor == factors.last) {
          writeDesignReviewPack(
            outputDir: output,
            shots: shots,
            localeLabel: designReviewLocaleLabel(locale),
          );
          expect(File('${output.path}/index.html').existsSync(), isTrue);
        }
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
