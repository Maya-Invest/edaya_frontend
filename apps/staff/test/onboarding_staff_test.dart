import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:edaya_staff/features/onboarding/staff/onboarding_staff_controller.dart'
    show StaffInviteFields;
import 'package:edaya_staff/features/onboarding/staff/onboarding_staff_step.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

const _guest = StaffInput(
  email: 'guest@example.test',
  role: 'secretary',
  identifier: 'ID-1',
);
const _login = 'me@example.test';

Finder _input(String name) => find.byKey(ValueKey('staff-$name'));

class _Form {
  final lifecycle = LevitScopeLifecycleController();
  List<StaffInput> saved = [];
  String? owner;
  int continued = 0, back = 0;
  Future<void> open(
    WidgetTester tester, {
    List<StaffInput> initial = const [],
  }) async {
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (_) {},
        child: MaterialApp(
          theme: edayaWebTheme(dark: false),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(Desk.group),
              child: OnboardingStaffStep(
                invites: initial,
                ownerIdentifier: 'Owner-1',
                loginEmail: _login,
                onChanged: (invites, id) {
                  saved = invites;
                  owner = id;
                },
                onContinue: () {
                  continued++;
                },
                onBack: () {
                  back++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

Future<void> _press(WidgetTester tester, String name) async {
  await tester.ensureVisible(_input(name));
  await tester.pumpAndSettle();
  await tester.tap(_input(name));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'review rejects self, duplicates, unsupported roles and malformed or reused staff IDs',
    () {
      bool valid(List<StaffInput> guests) =>
          validStaffInvites(guests, _login, ownerIdentifier: 'owner');
      expect(valid([]), isTrue);
      expect(valid([_guest]), isTrue);
      for (final row in const [
        StaffInput(email: '', role: 'secretary'),
        StaffInput(email: 'a@', role: 'secretary'),
        StaffInput(email: ' ME@example.test ', role: 'secretary'),
        StaffInput(email: ' Guest@example.test ', role: 'secretary'),
        StaffInput(email: 'other@example.test', role: 'unknown'),
        StaffInput(
          email: 'other@example.test',
          role: 'secretary',
          identifier: 'id-1',
        ),
        StaffInput(
          email: 'other@example.test',
          role: 'secretary',
          identifier: 'Owner',
        ),
        StaffInput(
          email: 'other@example.test',
          role: 'secretary',
          identifier: 'bad--id',
        ),
      ]) {
        expect(valid([_guest, row]), isFalse);
      }
      expect(validStaffInvites([], _login, ownerIdentifier: '-abc'), isFalse);
    },
  );

  testWidgets('new rows persist edits and skip keeps complete entries', (
    tester,
  ) async {
    final form = _Form();
    await form.open(tester);
    expect(find.text('Skip this step'), findsOneWidget);
    await tester.enterText(_input('owner'), 'O-2');
    expect(form.owner, 'O-2');
    await _press(tester, 'add');
    expect(form.saved.single.role, 'secretary');
    await tester.enterText(_input('email-0'), _login);
    await tester.pumpAndSettle();
    expect(find.text('You already have access.'), findsOneWidget);
    await _press(tester, 'continue');
    expect(form.continued, 0);
    await tester.enterText(_input('email-0'), _guest.email);
    await tester.enterText(_input('id-0'), 'ID-2');
    await _press(tester, 'role-0');
    await tester.tap(find.text('Accountant').last);
    await tester.pumpAndSettle();
    expect(form.saved.single.role, 'accountant');
    await _press(tester, 'add');
    await _press(tester, 'skip-incomplete');
    expect(form.continued, 1);
    expect(form.owner, 'O-2');
    expect(form.saved.single.identifier, 'ID-2');
    expect(form.saved.single.email, _guest.email);
    await form.close(tester);
  });

  testWidgets(
    'narrow enlarged text and keyed row deletion retain the right fields',
    (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final form = _Form();
      const second = StaffInput(email: 'next@example.test', role: 'cpe');
      await form.open(tester, initial: const [_guest, second]);
      final first = tester
          .element(_input('email-0'))
          .levit
          .find<StaffInviteFields>();
      final next = tester
          .element(_input('email-1'))
          .levit
          .find<StaffInviteFields>();
      expect(tester.takeException(), isNull);
      await _press(tester, 'remove-0');
      expect(first.isClosed, isTrue);
      expect(next.isClosed, isFalse);
      expect(next.email.text, second.email);
      expect(form.saved.single.email, second.email);
      await _press(tester, 'continue');
      expect(form.continued, 1);
      await form.close(tester);
      expect(next.isClosed, isTrue);
    },
  );

  testWidgets('owner validation blocks continuation even with no recipients', (
    tester,
  ) async {
    final form = _Form();
    await form.open(tester);
    await tester.enterText(_input('owner'), 'BAD-');
    await _press(tester, 'continue');
    expect(form.continued, 0);
    expect(find.textContaining('internal hyphens'), findsOneWidget);
    await tester.enterText(_input('owner'), '');
    await _press(tester, 'continue');
    expect(form.continued, 1);
    await tester.tap(find.text('Back'));
    expect(form.back, 1);
    await form.close(tester);
  });
}
