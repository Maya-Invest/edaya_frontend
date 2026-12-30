import 'package:edaya_admin_next/app/destinations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// Visits every page, alone and with a record open, in both languages.
/// A layout overflow or a build error fails the test by itself.
void visitEveryPage(Size size) {
  const records = {
    Destination.schools: 'school-003',
    Destination.organizations: 'organization-0',
    Destination.invitations: 'invitation-1',
    Destination.cases: 'case-0',
    Destination.grants: 'grant-0',
    Destination.deliveries: 'delivery-0001',
    Destination.jobs: 'job-0',
    Destination.audit: 'activity-2',
    Destination.operators: 'operator-claire',
    Destination.integrations: 'integration-1',
  };
  for (final language in const ['fr', 'en']) {
    for (final place in Destination.values) {
      testWidgets('${place.name} $language ${size.width.toInt()}', (tester) async {
        final id = records[place];
        await openApp(tester, place.path, language: language, size: size);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.takeException(), isNull);
        if (id == null) return;
        await openApp(tester, '${place.path}?id=$id', language: language, size: size);
        expect(tester.takeException(), isNull);
        expect(find.byTooltip(language == 'fr' ? 'Fermer' : 'Close'), findsWidgets);
      });
    }
  }
}
