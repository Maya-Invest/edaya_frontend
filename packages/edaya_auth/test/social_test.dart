import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'Guardian social challenge preserves MFA without issuing a native session',
    () async {
      final client = AuthClient(
        baseUrl: 'https://example.test',
        client: MockClient((req) async {
          if (req.method == 'GET') {
            expect(req.url.path, '/auth/edaya/social/providers');
            expect(req.url.queryParameters['application'], 'guardian');
            return http.Response('{"providers":["google"]}', 200);
          }
          expect(req.url.path, '/auth/edaya/social/login');
          expect(jsonDecode(req.body), {
            'application': 'guardian',
            'transaction': 'flow',
            'deviceKey': 'key',
          });
          return http.Response(
            '{"state":"totp_required","challenge":"pending"}',
            200,
          );
        }),
      );
      expect((await client.social('guardian', 'providers'))['providers'], [
        'google',
      ]);
      final result = await client.socialLogin(
        'guardian',
        'flow',
        register: false,
        deviceKey: 'key',
      );
      expect(result.error?.code, 'totp_required');
      expect(client.pendingChallenge, 'pending');
      expect(client.renewalCredential, isNull);
    },
  );
  test('Registration requires a verified invitation', () async {
    final client = AuthClient(
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        expect(req.url.path, '/auth/edaya/social/registration/complete');
        return http.Response(
          '{"code":"invitation_required","message":"Invitation required"}',
          403,
        );
      }),
    );
    expect(
      (await client.socialLogin(
        'guardian',
        'flow',
        register: true,
      )).error?.code,
      'invitation_required',
    );
    expect(client.renewalCredential, isNull);
  });
}
