import 'package:edaya_admin/app/destinations.dart';
import 'package:edaya_admin/core/nav.dart';
import 'package:edaya_admin/features/access/scopes.dart';
import 'package:edaya_admin/features/settings/sections.dart';
import 'package:edaya_admin/features/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../tooling/flutter_integration/route_inventory.dart';
import 'support.dart';

void main() {
  test('sign-in returns only to pages of this site', () {
    expect(safeReturn('/jobs?status=dead'), '/jobs?status=dead');
    for (final bad in [
      null, '', 'jobs', '//evil.test', r'/\evil.test', 'https://evil.test', '/%2f%2fevil.test', //
      '/login', '/a\nb',
    ]) {
      expect(safeReturn(bad), '/', reason: '$bad');
    }
  });

  test('date filters accept real days only', () {
    expect(utcBound('2026-02-28'), '2026-02-28T00:00:00.000Z');
    expect(utcBound('2026-02-28', end: true), '2026-02-28T23:59:59.999Z');
    for (final bad in [null, '2026-02-30', '28/02/2026', 'today']) {
      expect(utcBound(bad), isNull);
    }
  });

  test('every address of the Svelte admin has a new home', () {
    String? to(String old) => legacyRedirect(Uri.parse(old));
    expect(to('/billing'), '/');
    expect(to('/users?operator=a'), '/operators?id=a');
    expect(to('/activity?actorId=a&outcome=failed'), '/audit?actorId=a&outcome=failed');
    expect(to('/tenants?tab=invitations'), '/invitations');
    expect(to('/tenants?organization='), '/schools?organization=none');
    expect(to('/operations?tab=accounts'), '/accounts');
    expect(to('/operations?tab=notifications&outcome=failed'), '/deliveries?outcome=failed');
    expect(to('/organizations?detail=a'), '/organizations?id=a');
    expect(to('/support?detail=a&q=b'), '/support?q=b&view=all&id=a');
    expect(to('/support?unresolved=true&detail=a'), '/support?id=a');
    expect(to('/support?id=a'), isNull);
    expect(to('/schools'), isNull);
    expect(
      to('/operations?tab=jobs&status=failed&offset=25&detail=j1#job'),
      '/jobs?status=failed&id=j1&offset=25#job',
    );
    expect(to('/operations?delivery=d1&offset=50'), '/deliveries?id=d1&offset=50');
    expect(to('/support?tab=access&detail=g1'), '/support/access?id=g1');
    expect(to('/support?unresolved=false&detail=c1'), '/support?view=all&id=c1');
    expect(to('/tenants/?access=active&detail=s1'), '/schools?access=active&id=s1');
    expect(to('/tenants?tab=invitations&detail=i1&offset=25'), '/invitations?id=i1&offset=25');
  });

  test('a settings section never carries other values along', () {
    final merged = mergeSettings(
      {'a': 1, 'teacherCodesEnabled': true, 'teacherCodesDefault': false, 'revision': 4},
      settingsSections.firstWhere((s) => s.id == 'teacher-codes'),
      {'teacherCodesEnabled': false, 'teacherCodesDefault': true, 'a': 2},
    );
    expect(merged, {'a': 1, 'teacherCodesEnabled': false, 'teacherCodesDefault': true});
  });

  testWidgets('[admin.routes] every page is in the feature registry', (tester) async {
    await openApp(tester, '/');
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    final paths = registeredRoutePaths(router);
    expect(paths, containsAll([for (final place in Destination.values) place.path]));
    expect(paths.toSet(), hasLength(paths.length));
    reportRouteInventory(router);
  });

  testWidgets('every scope an integration can hold has a name', (tester) async {
    final api = await openApp(tester, '/integrations?id=integration-1');
    final context = tester.element(find.byType(Scaffold).first);
    final catalog = (await tester.runAsync(
      () => api.request<Map<String, dynamic>>('GET', '/core/authorization/permission-catalog'),
    ))!;
    for (final item in (catalog['items'] as List).cast<Map<String, dynamic>>()) {
      expect(scopeLabel(context, item['permission'] as String), isNot(item['permission']));
    }
    expect(scopeLabel(context, 'SOMETHING_NEW'), 'SOMETHING_NEW');
  });
}
