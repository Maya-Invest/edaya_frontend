import 'package:flutter_test/flutter_test.dart';

import '../support.dart';
import 'flow.dart';

void main() {
  flow('a day of attendance is taken, corrected and justified', (f) async {
    // Any school day of the term nobody has marked yet.
    final taken = {
      for (final row in await f.client.attendanceSheets.listAll({'classGroupId': 'ci-5a'}))
        '${row['date']}'.split('T').first,
    };
    final day = [
      for (var d = DateTime.utc(2026, 11, 2); d.month < 12; d = d.add(const Duration(days: 1)))
        if (d.weekday < 6) '$d'.split(' ').first,
    ].firstWhere((d) => !taken.contains(d));
    await f.open('/classes/ci-5a/attendance/daily:ci-5a:$day');
    final present = find.text('Present');
    final count = present.evaluate().length;
    expect(count, greaterThan(2));
    for (var i = 0; i < count; i++) {
      await tap(f.tester, i == 0 ? find.text('Absent').first : find.text('Present').at(i));
    }
    await f.send('Submit attendance');
    await f.press('Reason');
    await f.press('Accept the reason');
    await f.fill({'reason': 'Rendez-vous médical'});
    await f.send('Save decision');
    await f.see('Excused');
    final call = await f.client.getAttendanceCall({
      'occurrence': {'kind': 'daily', 'classGroupId': 'ci-5a', 'date': day},
    });
    expect(call['submitted'], isTrue);
    final records = call.list('records');
    expect(records, hasLength(count));
    expect(records.where((r) => r['status'] == 'present'), hasLength(count - 1));
    final absent = records.singleWhere((r) => r['status'] == 'absent');
    expect(absent['justificationStatus'], 'excused');
  });
}
