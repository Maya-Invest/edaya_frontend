import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart' show AppLocalizations;
import 'package:edaya_teacher_next/features/session/attendance_draft_queue.dart';
import 'package:edaya_teacher_next/features/session/live_session_controller.dart';
import 'package:edaya_teacher_next/features/session/logbook_page.dart';
import 'package:edaya_teacher_next/features/session/roll_call.dart';
import 'package:edaya_teacher_next/features/session/session_logbook_draft_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/teacher_demo.dart';

void main() {
  useTeacherDemo();

  testWidgets(
    'logbook reports a failed local write without clearing the draft',
    (tester) async {
      final pending = <Completer<void>>[];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LogbookForm(
              initial: const LogbookEdit.chapter('chapter', false),
              onDraft: (_) {
                final write = Completer<void>();
                pending.add(write);
                return write.future;
              },
              onSave: (_) async => null,
              close: () {},
            ),
          ),
        ),
      );
      final field = find.byType(TextField).first;
      await tester.enterText(field, 'old');
      await tester.enterText(field, 'latest');
      pending.first.completeError(StateError('old write'));
      await tester.pump();
      expect(find.text('Logbook not saved'), findsNothing);
      pending.last.completeError(StateError('unavailable'));
      await tester.pump();
      expect(find.text('Logbook not saved'), findsOneWidget);
      expect(find.text('latest'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('blocked finish explains the conflict and leads to the account', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: RollCall(
              rows: [
                LiveSessionStudent(
                  studentId: 'ada',
                  fullName: 'Ada',
                  initials: 'A',
                  status: AttendanceStatus.present,
                ),
              ],
              submitted: false,
              busy: false,
              pending: true,
              conflict: true,
              message: '',
              onSave: (_, _, _, _) async => true,
              onBulk: () async {},
              onFinish: () async => fail('blocked register submitted'),
              onSync: () async {},
              onMove: (_, _) async => false,
              windowOpen: false,
              schoolTime: (date) => date,
            ),
          ),
        ),
        GoRoute(
          path: '/account',
          builder: (_, _) => const Scaffold(body: Text('Account destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(byKey('roll-finish')).onPressed, isNull);
    expect(find.textContaining('My profile'), findsWidgets);
    await tester.tap(find.text('My profile'));
    await tester.pumpAndSettle();
    expect(find.text('Account destination'), findsOneWidget);
  });

  testWidgets(
    'photo pass stays on a rejected write and advances only once across a resize',
    (tester) async {
      final rows = [
        for (final name in ['Ada', 'Sam'])
          LiveSessionStudent(
            studentId: name,
            fullName: name,
            initials: name[0],
          ),
      ];
      var write = Completer<bool>();
      final requests = <String>[];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: RollCall(
              rows: rows,
              submitted: false,
              busy: false,
              pending: false,
              message: '',
              onSave: (row, status, comment, reason) {
                requests.add(row.studentId);
                return write.future;
              },
              onBulk: () async {},
              onFinish: () async {},
              onSync: () async {},
              onMove: (_, _) async => false,
              windowOpen: false,
              schoolTime: (date) => date,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Un élève à la fois'));
      await tester.pumpAndSettle();
      final mark = find.text('Présent');
      await tester.tap(mark);
      await tester.tap(mark);
      expect(requests, ['Ada']);
      write.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('1 sur 2'), findsOneWidget);
      write = Completer<bool>();
      await tester.tap(mark);
      write.complete(true);
      await tester.pump();
      await tester.tap(mark);
      expect(requests, ['Ada', 'Ada']);
      tester.view.physicalSize = const Size(1024, 768);
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpAndSettle();
      expect(find.text('2 sur 2'), findsOneWidget);
      expect(find.text('Sam'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(find.text('1 sur 2'), findsOneWidget);
      expect(requests, ['Ada', 'Ada']);
    },
  );
  testWidgets(
    'a delayed roster save leaves other pupils stable and accepts the next tap',
    (tester) async {
      final pupils = [
        for (final name in ['Ada', 'Sam', 'Eli'])
          LiveSessionStudent(
            studentId: name,
            fullName: name,
            initials: name[0],
          ),
      ];
      final queue = AttendanceDraftQueue();
      final first = Completer<bool>(), second = Completer<bool>();
      final sent = <String>[];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, update) => RollCall(
                rows: List.of(pupils),
                busy: false,
                submitted: false,
                pending: false,
                savingDraft: queue.writing.value,
                message: '',
                windowOpen: false,
                schoolTime: (date) => date,
                onSave: (row, status, _, _) async {
                  final result = queue.add(() async {
                    sent.add(row.studentId);
                    final accepted =
                        await (sent.length == 1 ? first : second).future;
                    if (accepted) {
                      final i = pupils.indexWhere(
                        (p) => p.studentId == row.studentId,
                      );
                      update(
                        () => pupils[i] = pupils[i].copyWith(status: status),
                      );
                    }
                    return accepted;
                  }, active: () => true);
                  update(() {});
                  try {
                    return await result;
                  } finally {
                    update(() {});
                  }
                },
                onFinish: () async {},
                onBulk: () async {},
                onSync: () async {},
                onMove: (_, _) async => false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Finder mark(String name, AttendanceStatus status) =>
          byKey('mark-${status.name}-$name');
      bool marked(String name, AttendanceStatus status) =>
          tester.widget<IconButton>(mark(name, status)).isSelected!;
      const present = AttendanceStatus.present,
          absent = AttendanceStatus.absent;
      final other = mark('Eli', present);
      final otherButton = tester.widget<IconButton>(other);
      final otherPlace = tester.getTopLeft(other);
      await tester.tap(mark('Ada', present));
      await tester.pump();
      expect(marked('Ada', present), isTrue);
      expect(sent, ['Ada']);
      expect(tester.widget<IconButton>(other), same(otherButton));
      await tester.tap(mark('Sam', absent));
      await tester.pump();
      expect(sent, ['Ada']);
      expect(marked('Sam', absent), isTrue);
      expect(find.text('2/3 renseignés'), findsOneWidget);
      first.complete(true);
      await tester.pump();
      expect(sent, ['Ada', 'Sam']);
      second.complete(false);
      await tester.pumpAndSettle();
      expect(marked('Ada', present), isTrue);
      expect(marked('Sam', absent), isFalse);
      expect(find.text('1/3 renseignés'), findsOneWidget);
      expect(tester.widget<IconButton>(other), same(otherButton));
      expect(tester.getTopLeft(other), otherPlace);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a pupil sheet fits its content and saves above the keyboard', (
    tester,
  ) async {
    const viewport = Size(390, 844);
    addTearDown(tester.view.resetViewInsets);
    final router = await startTeacherDemo(tester);
    router.push('/session/demo-math-a-lesson-1');
    await waitFor(tester, find.byType(RollCall));
    await tapOn(tester, find.byTooltip('Amina Koné'));
    final sheet = find.byType(BottomSheet);
    expect(tester.getSize(sheet).height, lessThan(viewport.height * .65));
    await tapOn(
      tester,
      find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate(
          (w) => w is ChoiceChip && w.tooltip == 'Présent',
        ),
      ),
    );
    await tester.enterText(
      find.descendant(of: sheet, matching: find.byType(TextFormField)).last,
      'En classe',
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await settle(tester, 4);
    final save = find.widgetWithText(FilledButton, 'Enregistrer');
    await tester.ensureVisible(save);
    await settle(tester, 2);
    expect(
      tester.getBottomRight(save).dy,
      lessThanOrEqualTo(viewport.height - 340),
    );
    await tapOn(tester, save);
    tester.view.resetViewInsets();
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('En classe'), findsOneWidget);
    expect(find.text('1/12 renseignés'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('phone', const Size(390, 844), 1.0),
    ('tablet', const Size(1024, 768), 1.0),
    ('narrow phone at 200 % text', const Size(320, 844), 2.0),
  ]) {
    testWidgets('a lesson goes from roll call to logbook on $name', (
      tester,
    ) async {
      final router = await startTeacherDemo(tester, size: size, scale: scale);
      router.push('/session/demo-math-a-lesson-1');
      await waitFor(tester, find.byType(RollCall));
      final absent = byKey('mark-absent-Amina Koné');
      await waitFor(tester, absent);
      final area = tester.getSize(absent);
      expect(area.height, greaterThanOrEqualTo(48));
      expect(area.width, greaterThanOrEqualTo(48));
      await tapOn(tester, absent);
      await tapOn(tester, byKey('roll-mark-remaining'));
      expect(tester.widget<IconButton>(absent).isSelected, isTrue);
      expect(find.text('12/12 renseignés'), findsOneWidget);
      // Finishing waits for every mark to be saved.
      await waitFor(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is FilledButton &&
              w.key == const ValueKey('roll-finish') &&
              w.onPressed != null,
        ),
      );
      await tapOn(tester, byKey('roll-finish'));
      await settle(tester, 20);

      await waitFor(tester, find.text('Appel terminé.'));
      await tapOn(tester, byKey('lesson-logbook'));
      await tapOn(tester, byKey('logbook-edit'));
      await tester.enterText(
        find
            .descendant(
              of: find.byType(LogbookForm),
              matching: find.byType(TextField),
            )
            .first,
        'Test du cahier',
      );
      await settle(tester, 2);
      await tapOn(tester, find.widgetWithText(FilledButton, 'Enregistrer'));
      await settle(tester);
      expect(find.byType(LogbookForm), findsNothing);
      expect(find.text('Test du cahier'), findsOneWidget);
      expect(tester.takeException(), isNull);
      router.go('/progress/cahier/demo-math-a-lesson-1');
      await waitFor(tester, find.text('Test du cahier'));
    });
  }
}
