import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('a student and a guardian, from arrival to departure', (f) async {
    await f.open('/school/students');
    await f.press('Add a student');
    await f.fill({'lastName': 'Essai ${f.mark}', 'firstName': 'Awa', 'classId': 'ci-6b'});
    await f.send('Add student');
    final student = f.id;
    Future<Json> read() => f.client.students.get(student);
    expect((await read())['lastName'], 'Essai ${f.mark}');
    Future<List<Json>> places() async => [
      for (final row in await f.client.enrollments.listAll({'studentId': student})) row,
    ];
    expect((await places()).single['classGroupId'], 'ci-6b');

    await f.press('Edit', first: true);
    await f.fill({'placeOfBirth': 'Abidjan'});
    await f.send('Save');
    expect((await read())['placeOfBirth'], 'Abidjan');

    await f.press('Write a note');
    await f.fill({'title': 'Lunettes', 'body': 'À placer devant'});
    await f.send('Save note');
    await f.see('Lunettes');

    await f.open('/school/guardians');
    await f.press('Add a guardian');
    await f.fill({
      'lastName': 'Essai ${f.mark}',
      'firstName': 'Fanta',
      'email': 'essai-${f.mark.toLowerCase()}@edaya.test',
      'invite': false,
    });
    await f.send('Add guardian');
    final guardian = f.id;
    expect((await f.client.guardians.get(guardian))['firstName'], 'Fanta');
    await f.press('Link a student');
    await f.fill({'studentId': 'Essai ${f.mark}'});
    await f.send('Link');
    final links = await f.client.guardianLinks.listAll({'guardianId': guardian});
    expect(links.single['studentId'], student);

    await f.press('Edit link');
    await f.press('End this link');
    await f.press('End the link');
    expect(await f.client.guardianLinks.listAll({'guardianId': guardian}), isEmpty);
    expect((await f.client.guardians.get(guardian))['firstName'], 'Fanta');
    expect((await read())['firstName'], 'Awa');

    await f.open('/school/students/$student/enrollments');
    await f.press('Left the school');
    await f.send('End the placement');
    expect((await places()).where((p) => p['endedAt'] == null && p['endDate'] == null), isEmpty);
    await f.press('Place in a class');
    await f.fill({'classId': 'ci-6a'});
    await f.send('Place');
    expect(
      (await places()).last['classGroupId'] == 'ci-6a' ||
          (await places()).first['classGroupId'] == 'ci-6a',
      isTrue,
    );
  });
}
