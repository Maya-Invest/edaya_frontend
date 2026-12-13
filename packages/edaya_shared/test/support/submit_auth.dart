import 'package:edaya_shared/src/features/auth/login_controller.dart';
import 'package:edaya_shared/src/features/auth/passwordless_login_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises explicit terms acceptance when the isolated API requires it.
Future<void> submitAuth(WidgetTester tester) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  final submit = find.byKey(const Key('auth-submit'));
  while (DateTime.now().isBefore(deadline)) {
    final acceptance = find.byKey(const Key('auth-terms-accept'));
    if (tester.any(acceptance)) {
      final checkbox = tester.widget<CheckboxListTile>(acceptance);
      if (checkbox.onChanged != null && checkbox.value != true) {
        await tester.ensureVisible(acceptance);
        await tester.tap(acceptance);
        await tester.pump();
      }
    }
    if (tester.any(submit) &&
        tester.widget<FilledButton>(submit).onPressed != null) {
      await tester.ensureVisible(submit);
      final form = find.byType(PasswordlessLoginForm);
      final controller = tester.any(form)
          ? tester.widget<PasswordlessLoginForm>(form).controller
          : null;
      final verifying = controller?.mode.value == LoginMode.verifyOtp;
      await tester.tap(submit);
      if (verifying && controller != null) {
        // Live API tests use real I/O. Let sign-in finish initializing the
        // session before advancing the frame that disposes the login route.
        const interval = Duration(milliseconds: 100);
        while (!controller.isClosed &&
            controller.isBusy.value &&
            DateTime.now().isBefore(deadline)) {
          if (tester.binding is LiveTestWidgetsFlutterBinding) {
            await Future<void>.delayed(interval);
          } else {
            await tester.pump(interval);
          }
        }
        await tester.pump();
        if (!controller.isClosed &&
            controller.mode.value == LoginMode.register) {
          expect(controller.registrationEligible.value, isTrue);
          await tester.ensureVisible(submit);
          await tester.tap(submit);
        }
      }
      return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail(
    'Authentication submit remained unavailable; inspect terms loading and acceptance.',
  );
}
