import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'flow.dart';

void main() {
  flow('an assessment is planned, marked, submitted and corrected', (f) async {
    const list = '/classes/ci-6b/evaluations?periodId=ci-2025-t1';
    await f.open('$list&do=new');
    await f.fill({'subject': '', 'title': 'Contrôle ${f.mark}', 'day': '2026-12-10'});
    await f.send('Create');
    final id = f.id;
    Future<Json> read() => f.client.assessments.get(id);
    expect((await read())['title'], 'Contrôle ${f.mark}');

    final fields = find.byWidgetPredicate(
      (w) => w is TextField && '${w.decoration?.suffixText}'.startsWith('/ '),
    );
    final count = fields.evaluate().length;
    expect(count, greaterThan(2));
    for (var i = 0; i < count; i++) {
      await f.tester.enterText(fields.at(i), i == 0 ? '12,5' : '${10 + i}');
      await settle(f.tester, 2);
    }
    await f.send('Save $count marks');
    Future<List<Json>> marks() => f.client.assessmentResults.listAll({'assessmentId': id});
    expect((await marks()).map((r) => r['score']), contains(12.5));

    await f.press('Submit the marks');
    await f.send('Submit');
    expect((await read())['marksStatus'], 'submitted');
    expect(find.text('Delete'), findsNothing);

    await f.press('Ask for a correction');
    await f.tester.enterText(fields.first, '14');
    await settle(f.tester, 2);
    await f.tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Why do these marks change?',
      ),
      'Erreur de saisie',
    );
    await settle(f.tester, 2);
    await f.send('Send for approval');
    final correction = (await f.client.runQuery('list-teacher-corrections', {
      'status': 'pending',
      'offset': 0,
      'limit': 50,
    })).list('items').firstWhere((r) => '$r'.contains(id));
    await f.open('/school/corrections/${correction.id}');
    // Nobody decides on their own request.
    expect(find.text('Approve'), findsNothing);
    await f.become('j.aka');
    await f.open('/school/corrections/${correction.id}');
    await f.press('Approve');
    expect((await marks()).map((r) => r['score']), contains(14));
  });

  flow('a draft assessment is edited, then deleted', (f) async {
    await f.open('/classes/ci-5a/evaluations?periodId=ci-2025-t1&do=new');
    await f.fill({'subject': '', 'title': 'Brouillon ${f.mark}', 'day': '2026-12-11'});
    await f.send('Create');
    final id = f.id;
    await f.press('Edit');
    await f.fill({'title': 'Corrigé ${f.mark}', 'coefficient': '2'});
    await f.send('Save');
    final row = await f.client.assessments.get(id);
    expect((row['title'], row['coefficient']), ('Corrigé ${f.mark}', 2));
    await f.press('Delete');
    await f.send('Delete');
    expect(await f.client.assessments.listAll({'id': id}), isEmpty);
  });
}
