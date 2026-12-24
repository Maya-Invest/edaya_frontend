import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fragment invitations keep their secret out of the redirected path', () {
    for (final role in ['guardian', 'teacher']) {
      final uri = Uri.parse('/account_linking/$role/link?b=0#token=opaque');
      final redirected = accountLinkingInvitationRoute(uri);
      expect(redirected, '/invite/$role/link#token=opaque');
      expect(mobileInvitationToken(Uri.parse(redirected)), 'opaque');
      expect(
        mobileInvitationToken(Uri.parse('/invite/$role/link#token=a&token=b')),
        isEmpty,
      );
    }
  });
  test('mobile redirects keep the token and drop routing hints', () {
    for (final role in ['guardian', 'teacher']) {
      for (final hint in [
        '',
        '?b=1',
        '?b=0',
        '?b=1&b=0',
        '?b=https://evil.test',
      ]) {
        final uri = Uri.parse(
          'https://other.test/account_linking/$role/a%2Fb$hint',
        );
        expect(accountLinkingInvitationRoute(uri), '/invite/$role/a%2Fb');
      }
    }
  });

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
        accountLinkingInvitationRoute(Uri.parse('/invite/teacher/abc')),
        '/invite/teacher/abc',
      );
      expect(
        accountLinkingInvitationRoute(Uri.parse('/invite/guardian/a%2Fb%20c')),
        '/invite/guardian/a%2Fb%20c',
      );
    },
  );
}
