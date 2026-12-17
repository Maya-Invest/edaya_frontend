import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'an invitation keeps the backend without copying other query values',
    () {
      for (final role in ['guardian', 'teacher']) {
        for (final hint in ['0', '1']) {
          final uri = Uri.parse('/account_linking/$role/abc?b=$hint&ignored=x');
          final route = accountLinkingInvitationRoute(role, 'abc', uri);
          expect(route, '/invite/$role/abc?b=$hint');
          expect(invitationBackend(Uri.parse(route)), hint);
        }
      }
      for (final path in [
        '/login?b=1',
        '/invite/teacher/t',
        '/invite/guardian/t?b=0&b=1',
        '/invite/guardian/t?b=2',
        '/invite/teacher/t?b=https://example.test',
        '/invite/teacher/?b=1',
        '/invite/unknown/t?b=1',
      ]) {
        expect(invitationBackend(Uri.parse(path)), isNull);
      }
    },
  );

  test('WhatsApp account_linking links count as invitation routes', () {
    expect(isInvitationRoutePath('/invite/guardian/token'), isTrue);
    expect(isInvitationRoutePath('/account_linking/guardian/token'), isTrue);
    expect(isInvitationRoutePath('/account_linking'), isFalse);
    expect(isInvitationRoutePath('/home'), isFalse);
  });

  test(
    'account_linking links map to the invitation route with an encoded token',
    () {
      expect(
        accountLinkingInvitationRoute('teacher', 'abc'),
        '/invite/teacher/abc',
      );
      expect(
        accountLinkingInvitationRoute('guardian', 'a/b c'),
        '/invite/guardian/a%2Fb%20c',
      );
    },
  );
}
