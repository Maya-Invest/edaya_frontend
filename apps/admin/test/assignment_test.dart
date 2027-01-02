import 'package:edaya_admin/demo/demo_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('finds Cocody among 1,000 schools and keeps the reason across organization search', (
    tester,
  ) async {
    final api = DemoApi(latency: Duration.zero);
    final sample = api.schools[5];
    api.schools
      ..clear()
      ..addAll([
        for (var i = 1; i <= 1000; i++)
          {
            ...sample,
            'id': 'school-$i',
            'name': switch (i) {
              999 => 'Central',
              1000 => 'Cocody',
              _ => 'School $i',
            },
          },
      ]);
    final organization = api.organizations.first;
    api.organizations
      ..clear()
      ..addAll([
        for (var i = 1; i <= 30; i++)
          {...organization, 'id': 'group-$i', 'name': 'Review $i', 'archived': i == 29},
      ]);

    await openApp(tester, '/tenants?access=active', api: api);
    expect(find.text('Cocody'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Cocody');
    await settle(tester);
    await tap(tester, find.text('Cocody').last);
    await tap(tester, find.text('Change organization'));
    await type(tester, 'reason', 'Review Cocody assignment');
    await tap(tester, find.text('No organization'));
    expect(find.text('Review 30'), findsNothing);
    final search = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == 'Organization name',
    );
    await tester.enterText(search, 'Review 29');
    await settle(tester);
    expect(find.text('Nothing matches.'), findsOneWidget);
    await tester.enterText(search, 'Review 30');
    await settle(tester);
    await tap(tester, find.text('Review 30').last);
    expect(find.text('Review Cocody assignment'), findsOneWidget);
    await tap(tester, find.text('Save organization'));
    expect(find.text('Organization saved'), findsOneWidget);
    await openApp(tester, '/schools?q=Cocody&id=school-1000', api: api);
    expect(find.text('Review 30'), findsWidgets);
    expect(find.text('Suspend access'), findsOneWidget);
    await openApp(tester, '/schools?q=Central&id=school-999', api: api);
    expect(find.text('Review 30'), findsNothing);
  });
}
