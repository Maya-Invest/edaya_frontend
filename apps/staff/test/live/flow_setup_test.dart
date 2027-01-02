import 'package:flutter_test/flutter_test.dart';

import 'flow.dart';

void main() {
  flow('a level, a class, a subject and a chapter are added', (f) async {
    await f.open('/configuration/structure/details?do=new');
    await f.fill({'name': 'Seconde ${f.mark}', 'shortName': 'S${f.mark}'});
    await f.send('Add');
    final level = (await f.client.gradeLevels.listAll({'name': 'Seconde ${f.mark}'})).single.id;

    await f.open('/configuration/structure/classes?do=new');
    await f.fill({
      'level': level,
      'name': '2nde ${f.mark}',
      'shortName': 'C${f.mark}',
      'capacity': '30',
    });
    await f.send('Create');
    final group = (await f.client.classGroups.listAll({'name': '2nde ${f.mark}'})).single;
    expect((group['gradeLevelId'], group['capacity']), (level, 30));
    await f.open('/configuration/structure/classes?do=new');
    await f.fill({
      'level': 'ci-gl-6',
      'name': 'Erreur ${f.mark}',
      'shortName': 'E${f.mark}',
      'capacity': '30',
    });
    await f.send('Create');
    final unused = (await f.client.classGroups.listAll({'name': 'Erreur ${f.mark}'})).single;
    Future<List<Json>> offerings() => f.client.classSubjects.listAll({'classGroupId': unused.id});
    final inherited = await offerings();
    expect(inherited, isNotEmpty);
    // The original request keeps a class with subjects intact.
    await expectLater(
      f.client.removeClassGroup({'classGroupId': unused.id}),
      throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
    );
    expect(await offerings(), unorderedEquals(inherited));
    await f.press('Delete');
    await f.press('Delete');
    expect(await offerings(), isEmpty);
    expect(await f.client.classGroups.listAll({'name': 'Erreur ${f.mark}'}), isEmpty);

    await f.open('/configuration/other/subject-categories?do=new');
    await f.fill({'name': 'Lettres ${f.mark}', 'shortName': 'K${f.mark}'});
    await f.send('Add');
    await f.open('/configuration/structure/subjects?level=$level&do=new');
    await f.fill({
      'name': 'Latin ${f.mark}',
      'shortName': 'L${f.mark}',
      'category': '',
      'coefficient': '2',
    });
    await f.send('Add');
    final subject = (await f.client.subjects.listAll({'gradeLevelId': level})).single;
    expect((subject['name'], subject['coefficient']), ('Latin ${f.mark}', 2));
    await f.open('/configuration/structure/subjects/${subject.id}/progression?do=add-chapter');
    await f.fill({'name': 'Déclinaisons', 'shortName': 'DEC'});
    await f.send('Add');
    expect(
      (await f.client.subjectMatters.listAll({'subjectId': subject.id})).single['name'],
      'Déclinaisons',
    );
  });

  flow('the small lists, a scale, a profile and a school year are kept', (f) async {
    await f.open('/configuration/other/staff-roles?do=new');
    await f.fill({'name': 'Infirmier ${f.mark}', 'shortName': 'I${f.mark}'});
    await f.send('Add');
    expect(await f.client.staffRoles.listAll({'name': 'Infirmier ${f.mark}'}), hasLength(1));

    await f.open('/configuration/grade-scales?do=new');
    await f.fill({'name': 'Sur 10 ${f.mark}', 'shortName': 'G${f.mark}', 'min': '0', 'max': '10'});
    await f.send('Create');
    expect(
      (await f.client.gradeScales.listAll({'name': 'Sur 10 ${f.mark}'})).single['maxScore'],
      10,
    );

    await f.open('/configuration/academic?do=new');
    await f.fill({'start': '2028-09-11', 'end': '2029-07-06', 'name': 'Année ${f.mark}'});
    await f.send('Create as draft');
    final year = (await f.client.academicYears.listAll({'name': 'Année ${f.mark}'})).single;
    expect(year['status'], 'draft');
  });

  flow('a teacher is added, given a subject and marked unavailable', (f) async {
    await f.open('/school/teachers?do=new');
    await f.fill({
      'lastName': 'Essai ${f.mark}',
      'firstName': 'Ali',
      'email': 'prof-${f.mark.toLowerCase()}@edaya.test',
    });
    await f.send('Add teacher');
    final id = f.id;
    expect((await f.client.teachers.get(id))['firstName'], 'Ali');
    await f.press('Assign subjects');
    await f.fill({'offers': 'French'});
    await f.send('Assign');
    expect(await f.client.teacherAssignments.listAll({'teacherId': id}), hasLength(1));
    await f.open('/school/teachers/$id/availability?do=away');
    await f.fill({'startTime': '08:00', 'endTime': '10:00'});
    await f.send('Save');
    final away = (await f.client.teacherUnavailabilities.listAll({'teacherId': id})).single;
    expect(away.s('startTime'), startsWith('08:00'));
  });
}
