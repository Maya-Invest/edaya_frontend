import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' show ApiError;
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/app_shell_page.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/app_shell/widgets/navigation.dart';
import 'package:edaya_staff/common/directory/directory_grid.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_staff/common/directory/grid_controller.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/features/assessments/assessments_controller.dart';
import 'package:edaya_staff/features/assessments/grading_controller.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/features/students/students_controller.dart';
import 'package:edaya_staff/features/teachers/teacher_profile_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'assessments_test.dart' show BookFixture;
import 'attendance_test.dart' show AttendanceFixture, path, sheet;
import 'class_roster_test.dart' show RosterFixture;
import 'staff_menu_test.dart' show link, withMenu;
import 'student_profile_test.dart' show StudentProfileFixture;
import 'teachers_test.dart' show TeacherFixture;

void _wide(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 980);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _inside(Type owner, Type type) =>
    find.descendant(of: find.byType(owner), matching: find.byType(type)).first;

GridController _grid(WidgetTester t) => t
    .element(_inside(DirectoryGrid, LayoutBuilder))
    .levit
    .find<GridController>();

StudentsController _students(WidgetTester t) =>
    t.element(find.byType(DirectoryList)).levit.find<StudentsController>();

// Count existing elements once, even if a control animates over many frames.
Set<Element> _track(Iterable<Element> elements) {
  final watched = elements.toSet(), rebuilt = <Element>{};
  final previous = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, built) {
    previous?.call(element, built);
    if (watched.contains(element)) rebuilt.add(element);
  };
  addTearDown(() => debugOnRebuildDirtyWidget = previous);
  return rebuilt;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();

  testWidgets(
    'display options and account overlay leave the workspace and data intact',
    (t) async {
      await withMenu(t, const Size(1440, 980), (menu, fixture) async {
        final directory = _students(t);
        final grid = _grid(t);
        final rows = grid.source.rows;
        final inbox = find.descendant(
          of: link(WorkspaceLink.personalInbox),
          matching: find.byType(InkWell),
        );
        final untouched = _track([
          t.element(find.byType(AppShellPage)),
          t.element(find.byType(Scaffold).first),
          t.element(find.byType(Navigation)),
          t.element(inbox),
          t.element(find.byType(DeskMenuSearch)),
        ]);
        expect(fixture.directoryReads, 1);
        directory.changeCardColumns(2);
        await t.pumpAndSettle();
        expect(directory.cardColumns, 2);
        directory.chooseOption('view');
        await t.pumpAndSettle();
        expect(directory.showingList, isFalse);
        expect(_grid(t), same(grid));
        final gridRebuilds = _track(find.byType(DirectoryGrid).evaluate());
        await menu.shell.accountAction(AccountAction.profile);
        await t.pumpAndSettle();
        final tabs = t.element(find.byType(DeskTabs));
        await t.tap(find.text('Notifications').last);
        await t.pumpAndSettle();
        expect(t.element(find.byType(DeskTabs)), same(tabs));
        expect(gridRebuilds, isEmpty);
        expect(untouched, isEmpty);
        expect(grid.source.rows, same(rows));
        expect(fixture.directoryReads, 1);
        menu.shell.router.open(Uri.parse('/school/students'));
        await t.pumpAndSettle();
        expect(fixture.directoryReads, 1);
        fixture.pending = Completer<void>();
        directory.submit('Aya');
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        expect(fixture.directoryReads, 2);
        expect(grid.isClosed, isTrue);
        expect(directory.data, isNull);
        fixture.pending!.complete();
        await t.pumpAndSettle();
        expect(directory.data, isNotNull);
      });
    },
  );

  testWidgets(
    'selection keeps the fitted table, checkbox state and loaded records',
    (t) async {
      await withMenu(t, const Size(1820, 980), (menu, fixture) async {
        final directory = _students(t);
        directory.chooseOption('view');
        await t.pumpAndSettle();
        final table = t.element(find.byType(DeskDataGrid));
        directory.select(true);
        await t.pumpAndSettle();
        expect(t.element(find.byType(DeskDataGrid)), same(table));
        final checkboxes = find.descendant(
          of: find.byType(DeskDataGrid),
          matching: find.byType(Checkbox),
        );
        expect(checkboxes, findsNWidgets(2));
        final rebuilt = _track([table]);
        await t.tap(checkboxes.last);
        await t.pumpAndSettle();
        expect(directory.selection, {'s'});
        expect(
          t.widgetList<Checkbox>(checkboxes).every((c) => c.value == true),
          isTrue,
        );
        await t.tap(checkboxes.first);
        await t.pumpAndSettle();
        expect(directory.selection, isEmpty);
        expect(rebuilt, isEmpty);
        directory.select(false);
        await t.pumpAndSettle();
        expect(t.element(find.byType(DeskDataGrid)), same(table));
        expect(fixture.directoryReads, 1);
      });
    },
  );

  testWidgets(
    'class refresh keeps navigation and only the new owner loads a roster',
    (t) async {
      _wide(t);
      final fixture = RosterFixture();
      final old = await fixture.mount(t, query: '');
      try {
        final data = t
            .element(find.byType(Navigation))
            .levit
            .find<ShellDataController>();
        const key = '/core/queries/get-staff-shell-supplement';
        final load = fixture.responses[key]!;
        final gate = Completer<void>();
        fixture.responses[key] = (r) async {
          await gate.future;
          return load(r);
        };
        final roster = link(WorkspaceLink.classStudents);
        final original = t.element(roster);
        final count = data.badge(WorkspaceLink.students);
        unawaited(data.refreshClasses());
        await t.pump();
        expect(data.loading, isTrue);
        expect(t.element(roster), same(original));
        expect(data.badge(WorkspaceLink.students), count);
        gate.complete();
        await t.pumpAndSettle();
        final reads = fixture.queries.length;
        await t.tap(
          find.descendant(of: roster, matching: find.byType(InkWell)),
        );
        await t.idle();
        expect(
          fixture.queries.length,
          reads,
          reason:
              'the outgoing school directory cannot start the new class request',
        );
        await t.pumpAndSettle();
        expect(old.isClosed, isTrue);
        expect(_students(t).classId, 'class');
        expect(fixture.queries.skip(reads).single['classGroupId'], 'class');
        final next = _students(t);
        next.shell.router.open(Uri.parse('/school/students'));
        await t.pumpAndSettle();
        expect(next.isClosed, isTrue);
        expect(fixture.queries.length, reads + 2);
        expect(fixture.queries.last, isNot(contains('classGroupId')));
      } finally {
        await fixture.close(t);
      }
    },
  );

  testWidgets('same-query refresh retains the grid, access denial clears it', (
    t,
  ) async {
    _wide(t);
    final f = RosterFixture();
    final directory = await f.mount(t, query: '');
    try {
      final grid = _grid(t);
      final initial = directory.data;
      final gate = Completer<void>();
      final load = f.directory!;
      f.directory = (params) async {
        await gate.future;
        return load(params);
      };
      unawaited(directory.refresh());
      await t.pump();
      expect(directory.data, same(initial));
      expect(directory.refreshing, isTrue);
      expect(_grid(t), same(grid));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      gate.complete();
      await t.pumpAndSettle();
      expect(_grid(t), same(grid));
      expect(directory.refreshing, isFalse);
      final rows = directory.data;
      f.directory = (_) async => throw ApiError(503, null);
      unawaited(directory.refresh());
      await t.pumpAndSettle();
      expect(_grid(t), same(grid));
      expect(directory.data, same(rows));
      expect(directory.retainedRefreshFailed, isTrue);
      f.directory = load;
      unawaited(directory.retry());
      await t.pumpAndSettle();
      expect(directory.retainedRefreshFailed, isFalse);
      expect(_grid(t), same(grid));
      f.directory = (_) async => throw ApiError(403, null);
      unawaited(directory.refresh());
      await t.pumpAndSettle();
      expect(directory.data, isNull);
      expect(grid.isClosed, isTrue);
    } finally {
      await f.close(t);
    }
  });

  testWidgets(
    'display changes and refresh preserve two pages and row selection',
    (t) async {
      _wide(t);
      final f = RosterFixture();
      final offsets = <int>[];
      f.directory = (params) async {
        final offset = int.parse(params['offset']!);
        offsets.add(offset);
        return {
          'total': 42,
          'rows': [
            for (var i = offset; i < offset + 40 && i < 42; i++)
              {'id': 's$i', 'firstName': 'Pupil $i', 'status': 'active'},
          ],
        };
      };
      final c = await f.mount(t, query: '?view=list&cardColumns=1');
      try {
        final grid = _grid(t);
        unawaited(c.append());
        await t.pumpAndSettle();
        expect(c.data!.records, hasLength(42));
        c.select(true);
        c.toggleRow(c.data!.records.last);
        await t.pumpAndSettle();
        c.changeCardColumns(2);
        await t.pumpAndSettle();
        expect(offsets, [0, 40]);
        expect(c.selection, {'s41'});
        final scroll = Scrollable.of(
          t.element(find.byType(DirectoryGrid)),
        ).position;
        scroll.jumpTo(620);
        await t.pumpAndSettle();
        unawaited(c.refresh());
        await t.pumpAndSettle();
        expect(offsets, [0, 40, 0, 40]);
        expect(c.data!.records, hasLength(42));
        expect(c.selection, {'s41'});
        expect(_grid(t), same(grid));
        expect(scroll.pixels, closeTo(620, 1));
      } finally {
        await f.close(t);
      }
    },
  );

  testWidgets(
    'student tabs preserve Close, portrait and the mounted directory',
    (t) async {
      _wide(t);
      final f = StudentProfileFixture();
      await f.mount(t, query: '/s/profile?view=list');
      try {
        final target = find.widgetWithText(ChoiceChip, 'Inscription');
        final chip = t.element(target);
        final close = t.element(find.byIcon(Icons.close).first);
        final profile = chip.levit.find<StudentProfileController>();
        final portrait = t
            .element(_inside(PersonPortrait, DeskGroup))
            .levit
            .find<PersonPortraitController>();
        final grid = t.element(find.byType(DirectoryGrid, skipOffstage: false));
        await t.tap(target);
        await t.pumpAndSettle();
        expect(t.element(target), same(chip));
        expect(t.widget<ChoiceChip>(target).selected, isTrue);
        expect(t.element(find.byIcon(Icons.close).first), same(close));
        expect(chip.levit.find<StudentProfileController>(), same(profile));
        expect(portrait.isClosed, isFalse);
        expect(
          t.element(find.byType(DirectoryGrid, skipOffstage: false)),
          same(grid),
        );
      } finally {
        await f.close(t);
      }
    },
  );

  testWidgets('teacher assignment tab keeps the clicked chip', (t) async {
    final f = TeacherFixture();
    await f.open(t, '/school/teachers/w/profile');
    try {
      final target = find.byType(ChoiceChip).at(1);
      final chip = t.element(target);
      final c = chip.levit.find<TeacherProfileController>();
      await t.tap(target);
      await t.pumpAndSettle();
      expect(c.tab, 'assignments');
      expect(t.element(target), same(chip));
      expect(chip.levit.find<TeacherProfileController>(), same(c));
    } finally {
      await f.close(t);
    }
  });

  testWidgets('assessment list, detail and grading share one book per term', (
    t,
  ) async {
    _wide(t);
    final f = BookFixture();
    await f.start(t, '');
    try {
      const key = '/core/queries/get-assessment-editor-context';
      final book = f.controller<AssessmentsController>();
      await t.tap(find.text('Geometry'));
      await t.pump();
      expect(find.byType(DeskTabs), findsOneWidget);
      final tabs = t.element(find.byType(DeskTabs));
      await t.pumpAndSettle();
      await t.tap(find.text('Notation'));
      await t.pumpAndSettle();
      expect(t.element(find.byType(DeskTabs)), same(tabs));
      expect(book.tab, 'grading');
      await t.tap(find.byTooltip('Retour à la liste'));
      await t.pumpAndSettle();
      expect(f.controller<AssessmentsController>(), same(book));
      expect(book.id, isNull);
      expect(f.paths.where((path) => path == key), hasLength(1));
    } finally {
      await f.close();
    }
  });

  testWidgets('bare assessment links still find other terms after list load', (
    t,
  ) async {
    final f = BookFixture()..older = true;
    await f.start(t, '');
    try {
      final book = f.controller<AssessmentsController>();
      expect(book.period?['id'], 'p');
      const details = '/classes/g/evaluations/e/details';
      f.router.open(Uri.parse(details));
      await t.pumpAndSettle();
      expect(book.period?['id'], 'old');
      expect(book.item?.id, 'e');
      f.router.open(Uri.parse('$details?periodId=p'));
      await t.pumpAndSettle();
      expect(book.period?['id'], 'p');
      expect(book.item, isNull);
    } finally {
      await f.close();
    }
  });

  testWidgets('an attendance tap updates only the edited student’s chips', (
    t,
  ) async {
    _wide(t);
    final f = AttendanceFixture();
    final load = f.responses['/core/queries/get-attendance-call']!;
    f.responses['/core/queries/get-attendance-call'] = (r) async {
      final initial = await load(r) as Map<String, dynamic>;
      initial['students'] = [
        ...initial['students'],
        for (int i = 0; i < 28; i++) {'id': 'x$i', 'firstName': 'Name $i'},
      ];
      return initial;
    };
    await f.open(t, '$path/$sheet');
    try {
      final present = find.widgetWithText(ChoiceChip, 'Présent');
      expect(present, findsNWidgets(30));
      final chip = t.element(present.first);
      final rebuilt = _track(present.evaluate());
      await t.tap(present.first);
      await t.pumpAndSettle();
      expect(t.element(present.first), same(chip));
      expect(t.widget<ChoiceChip>(present.first).selected, isTrue);
      expect(rebuilt, {chip});
      expect(f.attendanceWrites, isEmpty);
    } finally {
      await f.close(t);
    }
  });

  testWidgets(
    'a score edit retains focus and leaves the other 29 inputs alone',
    (t) async {
      _wide(t);
      final f = BookFixture();
      f.responses['/core/queries/get-assessment-marks-review'] = (_) async => {
        ...f.snapshot,
        'students': [
          for (int i = 0; i < 30; i++) {'id': 'id$i', 'firstName': 'Name $i'},
        ],
      };
      await f.start(
        t,
        '/e/grading?task=grade-entry&taskTarget=e&taskPanel=entry',
      );
      try {
        final c = f.controller<GradeEntryController>();
        c.fields('id0').focus.requestFocus();
        await t.pumpAndSettle();
        final fields = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Note',
        );
        expect(fields, findsNWidgets(30));
        final first = t.element(fields.first);
        final rebuilt = _track(fields.evaluate());
        t.testTextInput.enterText('7');
        await t.pumpAndSettle();
        expect(c.pending, ['id0']);
        expect(c.fields('id0').focus.hasFocus, isTrue);
        expect(rebuilt, {first});
        expect(f.writes, isEmpty);
      } finally {
        await f.close();
      }
    },
  );
}
