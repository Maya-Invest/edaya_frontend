import 'dart:io';

import 'package:edaya_staff/core/rust_api.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';
import 'server.dart';

void main() {
  flow('a colleague is added, given a right and invited', (f) async {
    await f.open('/school/staff?do=new');
    final email = 'agent-${f.mark.toLowerCase()}@edaya.test';
    await f.fill({
      'lastName': 'Essai ${f.mark}',
      'firstName': 'Ama',
      'email': email,
      'invite': true,
    });
    await f.send('Add');
    final id = f.id;
    expect((await f.client.staffMembers.get(id))['email'], email);
    final invitation = (await f.client.accountInvitations.listAll({
      'kind': 'staff',
      'targetId': id,
    })).single;
    expect(invitation['targetId'], id);
    expect(invitation['contactValue'], isNot(email));
    expect(invitation['status'], 'pending');
    await f.press('Rights');
    await f.press('Give a right');
    await f.fill({'what': ''});
    await f.press('See what changes');
    await f.press('Apply');
    await f.see('Manage academic dictionary');
    Future<List<Json>> permissions() => f.client.staffPermissionAssignments.listAll({
      'schoolId': f.work.schoolId,
      'staffId': id,
      'academicYearId': f.work.yearId,
      'status': 'active',
    });
    expect((await permissions()).single['permission'], 'ACADEMIC_CATALOG_MANAGE');
    await f.press('Take this right away');
    await f.press('Take away');
    expect(await permissions(), isEmpty);
  });

  // A page crawl can run alongside the flows on the same demo school.
  final colleagueName = Platform.environment['EDAYA_WHO'] == 'm.zongo' ? 'f.assi' : 'm.zongo';
  flow(
    'suspending a colleague also blocks reads from their open session',
    (f) async {
      // An independent sign-in keeps the original tab open when the owner signs in.
      final second = (await f.tester.runAsync(() => signIn(demo(colleagueName))))!;
      addTearDown(second.httpClient.close);
      final colleague = schoolClient(second, f.work.member, f.work.yearId);
      final staff = f.work.member.actor;
      expect((await colleague.students.get('ci-s4')).id, 'ci-s4');
      await f.become('a.kone');
      await f.open('/school/staff/$staff');
      await f.press('More');
      await f.press('Suspend access');
      try {
        await f.press('Suspend');
        expect((await f.client.staffMembers.get(staff))['isActive'], isFalse);
        await expectLater(
          colleague.students.get('ci-s4'),
          throwsA(isA<ApiError>().having((e) => e.status, 'status', anyOf(401, 403))),
        );
        expect((await f.client.students.get('ci-s4')).id, 'ci-s4');
      } finally {
        await f.client.runCommand('update-staff-member-status', {
          'staffId': staff,
          'isActive': true,
        });
        expect((await f.client.staffMembers.get(staff))['isActive'], isTrue);
      }
    },
    as: colleagueName,
    exclusive: true,
  );

  flow('an access profile is written, then edited', (f) async {
    await f.open('/configuration/permission-profiles?do=new');
    await f.fill({'name': 'Accueil ${f.mark}', 'shortName': 'A${f.mark}'});
    await f.press('Select all', first: true);
    await f.send('Create');
    await f.press('Accueil ${f.mark}');
    await f.press('Edit');
    await f.fill({'description': 'Accueil des familles'});
    await f.press('See what changes');
    await f.press('Apply');
    await f.see('Accueil des familles');
  });

  flow('the school profile and its habits are edited', (f) async {
    await f.open('/configuration/school?do=identity');
    final name = 'Cocody ${f.mark}';
    await f.fill({'shortName': name});
    await f.press('Save');
    if (f.page.contains('Apply')) await f.press('Apply');
    expect((await f.client.schools.get(f.work.schoolId))['shortName'], name);
    await f.open('/configuration/school-preferences?do=preferences');
    await f.press('Off');
    await f.send('Save');
    await f.open('/configuration/school-preferences?do=preferences');
    await f.press('As the platform decides');
    await f.send('Save');
  });
}
