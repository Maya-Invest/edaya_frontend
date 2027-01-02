import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/src/features/account/business_preferences_page.dart';
import 'package:edaya_shared/src/l10n/app_localizations.dart';
import 'package:edaya_shared/src/l10n/l10n_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'guardian_profile_widget_test.dart' show GuardianSession;

class PreferencesTransport implements Transport {
  final settings = <String, dynamic>{
    'primaryPhone': '+2250700000001',
    'primaryEmail': 'login@example.test',
    'customPhone': null,
    'customEmail': null,
    'phoneSource': 'use_sign_in',
    'emailSource': 'use_sign_in',
    'phoneEnabled': true,
    'pushEnabled': true,
    'emailEnabled': true,
    'phoneMethod': 'whatsapp',
    'methods': <String>['sms'],
    'defaultMethod': 'sms',
  };
  final writes = <String>[];
  final bodies = <Map<String, dynamic>>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (method == 'POST') {
      writes.add(path);
      bodies.add(Map<String, dynamic>.from(options?.body as Map? ?? {}));
    }
    if (path.endsWith('/preferences')) settings.addAll(bodies.last);
    if (path.endsWith('/verify')) return {'challenge': 'test-challenge'} as T;
    if (path.endsWith('/confirm')) {
      final input = options!.body as Map;
      if (input['code'] != '123456')
        throw ApiError(422, {'code': 'invalid_code'});
      settings.addAll({
        'customPhone': '+2250700000002',
        'phoneSource': 'custom',
      });
    }
    return Map<String, dynamic>.of(settings) as T;
  }
}

/// Identity notification-language routes behind a real [AuthClient].
class LanguageServer {
  String? stored;
  bool failSelect = false;
  final requests = <String>[];
  late final auth = AuthClient(
    baseUrl: 'https://api.example.test',
    client: MockClient((request) async {
      final body = request.body.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      requests.add('${request.url.path} ${request.body}');
      var status = 200;
      switch (request.url.path) {
        case '/auth/edaya/notification-language':
          break;
        case '/auth/edaya/notification-language/select':
          if (failSelect) {
            status = 503;
          } else {
            stored = body['locale'] as String?;
          }
        default:
          status = 404;
      }
      return http.Response(
        jsonEncode(status == 200 ? {'locale': stored} : {'code': 'failed'}),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

Widget preferencesApp(
  String language,
  PreferencesTransport transport,
  LanguageServer server, {
  bool scaled = false,
}) => LScope(
  name: 'prefs-$language-$scaled',
  configure: (scope) => scope.put<AuthClient>(() => server.auth),
  child: MaterialApp(
    locale: Locale(language),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: scaled
        ? (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          )
        : null,
    home: BusinessPreferencesPage(
      session: GuardianSession(),
      client: () => SchoolClient(transport),
    ),
  ),
);

Future<void> reveal(
  WidgetTester tester,
  Finder target, {
  double delta = 120,
}) async {
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
}

Finder languageOption(String? locale) =>
    find.byKey(ValueKey('notification-language-$locale'));

bool selected(WidgetTester tester, String? locale) =>
    tester
        .widget<RadioGroup<String?>>(find.byType(RadioGroup<String?>))
        .groupValue ==
    locale;

void main() {
  for (final language in ['fr', 'en']) {
    testWidgets('phone settings and verification reflow at 200% in $language', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final transport = PreferencesTransport();
      final server = LanguageServer();
      await tester.pumpWidget(
        preferencesApp(language, transport, server, scaled: true),
      );
      await tester.pumpAndSettle();
      await reveal(tester, languageOption('en'));
      await tester.tap(languageOption('en'));
      await tester.pumpAndSettle();
      expect(server.stored, 'en');
      expect(tester.takeException(), isNull);
      final change = find.byKey(const ValueKey('business-phone-change'));
      await reveal(tester, change, delta: -120);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: change, matching: find.byType(Text)),
            )
            .semanticsLabel,
        language == 'fr'
            ? 'Vérifier une autre coordonnée, Téléphone'
            : 'Verify another contact, Phone',
      );
      await tester.tap(change);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
    testWidgets(
      'a verified change preserves the old phone and the saved unavailable method in $language',
      (tester) async {
        final transport = PreferencesTransport();
        final tr = lookupAppLocalizations(Locale(language));
        await tester.pumpWidget(
          preferencesApp(language, transport, LanguageServer()),
        );
        await tester.pumpAndSettle();
        expect(find.text('+2250700000001'), findsOneWidget);
        expect(
          find.text('WhatsApp · ${tr.messagingUnavailable}'),
          findsOneWidget,
        );
        final change = find.text(tr.messagingChange).last;
        await tester.ensureVisible(change);
        await tester.tap(change);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '+2250700000002');
        await tester.pump();
        await tester.tap(find.text(tr.sendCodeButton));
        await tester.pumpAndSettle();
        expect(transport.settings['phoneSource'], 'use_sign_in');
        await tester.enterText(find.byType(TextField), '123456');
        await tester.pump();
        await tester.tap(find.text(tr.verifyCode));
        await tester.pumpAndSettle();
        expect(find.text('+2250700000002'), findsOneWidget);
        expect(transport.writes, [
          '/core/me/messaging/verify',
          '/core/me/messaging/confirm',
        ]);
      },
    );
    testWidgets(
      'notification language loads and saves through the auth client in $language',
      (tester) async {
        final transport = PreferencesTransport();
        final server = LanguageServer()..stored = 'fr';
        final tr = lookupAppLocalizations(Locale(language));
        await tester.pumpWidget(preferencesApp(language, transport, server));
        await tester.pumpAndSettle();
        expect(server.requests.first, '/auth/edaya/notification-language {}');
        await reveal(tester, languageOption(null));
        expect(find.text(tr.notificationLanguageTitle), findsOneWidget);
        expect(find.text(tr.messagingSchoolDefault), findsOneWidget);
        expect(find.text(tr.settingsLanguageFrench), findsOneWidget);
        expect(find.text(tr.settingsLanguageEnglish), findsOneWidget);
        expect(selected(tester, 'fr'), isTrue);

        await tester.tap(languageOption('en'));
        await tester.pumpAndSettle();
        expect(server.stored, 'en');
        expect(selected(tester, 'en'), isTrue);

        await tester.tap(languageOption(null));
        await tester.pumpAndSettle();
        expect(server.stored, isNull);
        expect(selected(tester, null), isTrue);
        expect(server.requests.skip(1).toList(), [
          '/auth/edaya/notification-language/select {"locale":"en"}',
          '/auth/edaya/notification-language/select {"locale":null}',
        ]);

        server.failSelect = true;
        await tester.tap(languageOption('fr'));
        await tester.pumpAndSettle();
        expect(selected(tester, null), isTrue);
        expect(
          find.text(systemL10n().accountActionFailed, skipOffstage: false),
          findsOneWidget,
        );
        expect(transport.writes, isEmpty);
      },
    );
    testWidgets('preference writes no longer send a locale in $language', (
      tester,
    ) async {
      final transport = PreferencesTransport();
      final tr = lookupAppLocalizations(Locale(language));
      await tester.pumpWidget(
        preferencesApp(language, transport, LanguageServer()),
      );
      await tester.pumpAndSettle();
      final push = find.widgetWithText(
        SwitchListTile,
        tr.guardianPushNotifications,
      );
      await reveal(tester, push);
      await tester.tap(push);
      await tester.pumpAndSettle();
      expect(transport.writes, ['/core/me/messaging/preferences']);
      expect(transport.bodies.single, {'pushEnabled': false});
      expect(transport.bodies.single.containsKey('locale'), isFalse);
    });
  }
}
