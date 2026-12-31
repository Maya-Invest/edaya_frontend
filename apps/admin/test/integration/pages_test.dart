@Tags(['integration'])
library;

import 'package:edaya_admin/app/destinations.dart';
import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'server.dart';

void main() {
  for (final size in const [Size(1440, 1000), Size(390, 844)]) {
    testWidgets(
      '[admin.pages.${size.width > 600 ? 'desktop' : 'phone'}] every page on real records',
      (tester) async {
        final data = Seeded();
        await tester.runAsync(data.fill);
        await enter(tester, size: size);
        expect(tester.getSize(find.byType(MaterialApp)), size);
        final admin = data.admin;
        Future<String> first(Future<dynamic> Function() list, [String key = 'id']) async =>
            (((await tester.runAsync(list)) as Map)['items'] as List).first[key] as String;
        final people = (await tester.runAsync(admin.list))!;
        final page = {'limit': 1};
        final records = {
          Destination.schools: data.school,
          Destination.organizations: data.organization,
          Destination.invitations: await first(() => admin.listCreationInvitations(page)),
          Destination.cases: data.consentCase,
          Destination.grants: data.grant,
          Destination.deliveries: 'browser-delivery',
          Destination.audit: await first(() => admin.listActivity(page)),
          Destination.operators: people.last['id'] as String,
          Destination.integrations: await first(() => admin.listIntegrations(page)),
        };
        for (final place in Destination.values) {
          for (final query in [
            <String, String?>{},
            if (records[place] case final id?) {'id': id},
          ]) {
            tester.element(find.byType(Scaffold).first).nav.open(place.path, query);
            await settle(tester);
            await idle(tester);
            final text = words(tester);
            debugPrint('## ${place.name} ${query.isEmpty ? '' : 'record'}: $text');
            expect(tester.takeException(), isNull);
            expect(find.text('Send me a code').evaluate().isEmpty && text.length > 80, isTrue);
            expect(text, isNot(contains('Enter your code')));
            expect(find.byType(FailedState), findsNothing, reason: place.name);
            expect(find.byType(ErrorWidget), findsNothing, reason: place.name);
            expect(find.byType(LoadingState), findsNothing, reason: place.name);
            // Names, never raw ids, wherever the API lets the page know them.
            expect(text.contains(data.school) && place != Destination.schools, isFalse);
          }
        }
      },
      skip: skipReason != null,
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
