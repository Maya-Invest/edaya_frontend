import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The sign-in protocol, answered in memory. Any contact works, and the code is
/// always 246810. Contacts select what happens next:
///
/// - `new@` offers to create an account, `stranger@` refuses it
/// - `setup@` asks to set up an authenticator, `totp@` asks for its code
/// - `phone` numbers behave like a plain email
http.Client demoAuthClient({bool signedIn = true}) {
  var session = signedIn;
  var contact = '';
  const code = '246810';
  const user = {'id': 'subject-amina', 'email': 'amina@demo.edaya.test'};
  int now() => DateTime.now().millisecondsSinceEpoch;
  Map<String, Object?> done() {
    session = true;
    return {'user': user, 'token': 'demo-renewal'};
  }

  Map<String, Object?> otp() => {
    'challenge': 'challenge-${now()}',
    'channel': contact.contains('@') ? 'email' : 'whatsapp',
    'delivery': 'accepted',
    'lifecycle': 'pending',
    'expiresAt': now() + 300000,
    'nextResendAt': now() + 20000,
    'serverNow': now(),
    'actions': {'resend': true},
  };

  return MockClient((request) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final path = request.url.path;
    final Map<String, dynamic> body = request.body.isEmpty
        ? const {}
        : jsonDecode(request.body) as Map<String, dynamic>;
    (int, Object?) answer(String end) {
      if (end == '/session') {
        return session
            ? (
                200,
                {
                  'session': {'id': 'demo-session', 'userId': user['id']},
                  'user': user,
                },
              )
            : (401, {'code': 'unauthenticated'});
      }
      if (end == '/access-token') {
        return (
          200,
          {
            'accessToken': 'demo.access.token',
            'expiresAt': DateTime.now().add(const Duration(minutes: 5)).toUtc().toIso8601String(),
          },
        );
      }
      if (end == '/methods') {
        return (
          200,
          {
            'publicAccountRegistration': true,
            'methods': [
              {'kind': 'email', 'available': true},
              {
                'kind': 'phone',
                'available': true,
                'channels': ['whatsapp'],
                'defaultChannel': 'whatsapp',
              },
            ],
          },
        );
      }
      if (end == '/terms') {
        final fr = request.url.queryParameters['locale'] != 'en';
        return (
          200,
          {
            'enforced': true,
            'document': {
              'title': fr ? 'Conditions d’utilisation' : 'Terms of use',
              'version': 'demo-1',
              'documentHash': 'demo',
              'status': 'published',
              'locale': fr ? 'fr' : 'en',
              'sections': [
                {
                  'heading': fr ? 'Démonstration' : 'Demonstration',
                  'paragraphs': [
                    fr
                        ? 'Ces conditions sont un exemple. Aucune donnée ne quitte ce navigateur.'
                        : 'These terms are an example. No data leaves this browser.',
                  ],
                },
              ],
            },
          },
        );
      }
      if (end == '/otp/start') {
        contact = '${body['value']}';
        return (200, otp());
      }
      if (end == '/otp/resend' || end == '/otp/status') return (200, otp());
      if (end == '/totp/enroll') {
        return (200, {'challenge': 'enroll', 'secret': 'DEMOKEYDEMOKEYDEMOKEYDEMOKEYDEMO'});
      }
      if (end == '/registration/complete') return (200, done());
      if (end == '/security') return (200, {'totpEnabled': true, 'totpRequired': true});
      if (end == '/sign-out') {
        session = false;
        return (200, {'success': true});
      }
      if (body['code'] != code && end != '/recovery') return (400, {'code': 'invalid_code'});
      if (end == '/otp/verify') {
        if (contact.startsWith('new@') || contact.startsWith('stranger@')) {
          return (
            200,
            {
              'state': 'registration_required',
              'challenge': 'register',
              'proof': 'demo-proof',
              'expiresAt': now() + 600000,
              'eligible': contact.startsWith('new@'),
            },
          );
        }
        if (contact.startsWith('totp@')) {
          return (200, {'state': 'totp_required', 'challenge': 'totp'});
        }
        if (contact.startsWith('setup@')) {
          return (200, {'state': 'enrollment_required', 'challenge': 'enroll'});
        }
        return (200, done());
      }
      if (end == '/totp/confirm') {
        return (
          200,
          {
            ...done(),
            // As long and as many as the server sends.
            'recoveryCodes': [
              for (var i = 0; i < 10; i++) 'demo-$i-not-a-real-recovery-code-0000000000000',
            ],
          },
        );
      }
      if (end == '/totp/verify') return (200, done());
      // A recovery code replaces a lost authenticator, so a new one comes next.
      if (end == '/recovery') {
        return (200, {'state': 'enrollment_required', 'challenge': 'enroll'});
      }
      return (404, {'code': 'not_found'});
    }

    final (status, data) = answer(path.substring(path.indexOf('/edaya') + 6));
    return http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}
