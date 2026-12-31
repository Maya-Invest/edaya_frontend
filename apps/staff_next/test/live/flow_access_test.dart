import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('a colleague is added, given a right and invited', (f) async {
    await f.open('/school/staff?do=new');
    final email = 'agent-${f.mark.toLowerCase()}@edaya.test';
    await f.fill({
      'lastName': 'Essai ${f.mark}',
      'firstName': 'Ama',
      'email': email,
      'invite': false,
    });
    await f.send('Add');
    final id = f.id;
    expect((await f.client.staffMembers.get(id))['email'], email);
    await f.press('Rights');
    await f.press('Give a right');
    await f.fill({'what': ''});
    await f.press('See what changes');
    await f.press('Apply');
    await f.see('Manage academic dictionary');
  });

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
    debugPrintPage(f);
    await f.open('/configuration/school-preferences?do=preferences');
    await f.press('Off');
    await f.send('Save');
    await f.open('/configuration/school-preferences?do=preferences');
    await f.press('As the platform decides');
    await f.send('Save');
  });
}

void debugPrintPage(Flow f) => debugPrint('?? ${f.page}');
