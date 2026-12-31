import 'package:edaya_staff_next/features/talk/audience.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';
import 'server.dart';

void main() {
  flow('a family writes, the school answers and closes', (f) async {
    final mine = {
      for (final link in await f.client.guardianLinks.listAll({'studentId': 'ci-s2'}))
        link.s('guardianId'),
    };
    final parent = (await f.client.guardians.listAll()).firstWhere(
      (g) => g.opt('email') != null && mine.contains(g.id),
    );
    final family = (await f.tester.runAsync(
      () => familyClient(parent.s('email'), school: f.work.schoolId, guardian: parent.id),
    ))!;
    await family.runCommand('start-conversation', {
      'requestId': 'req-${f.mark}',
      'destination': 'school',
      'studentId': 'ci-s2',
      'subject': 'Cantine ${f.mark}',
      'body': 'Bonjour, quel est le menu ?',
    });
    await f.open('/school/messages');
    await f.press('Cantine ${f.mark}');
    await f.see('quel est le menu');
    final box = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Write your reply',
    );
    await f.tester.enterText(box, 'Il est affiché chaque lundi.');
    await f.press('Send and close');
    await f.see('Il est affiché chaque lundi.');
    await f.see('Closed');
  });

  flow('an announcement is drafted, published, delivered and archived', (f) async {
    await f.open('/school/announcements?do=new');
    await f.fill({'title': 'Réunion ${f.mark}', 'content': 'Jeudi à 18 h.'});
    await f.choose<AudienceField>('4ème 1');
    await f.send('Save the draft');
    final id = f.id;
    expect((await f.client.announcements.get(id))['status'], 'draft');
    await f.press('Publish');
    await f.send('Publish now');
    expect((await f.client.announcements.get(id))['status'], 'published');
    await f.until(
      () => f.client.messageDeliveries.listAll({'announcementId': id}),
      (rows) => rows.isNotEmpty,
    );
    await f.press('Archive');
    await f.send('Archive');
    expect((await f.client.announcements.get(id))['status'], 'archived');
  });

  flow('a campaign is prepared, opened and stopped', (f) async {
    await f.open('/school/family-feedback?do=new');
    await f.fill({'title': 'Avis ${f.mark}', 'template': ''});
    await f.press(f.page.split(' | ').firstWhere((w) => w.startsWith('4ème 1 · ')));
    await f.send('Save');
    final id = f.id;
    await f.see('Avis ${f.mark}');
    await f.press('Open now');
    await f.send('Open now');
    await f.press('Stop the answers');
    await f.send('Stop the answers');
    debugPrint('?? $id ${f.page}');
  });
}
