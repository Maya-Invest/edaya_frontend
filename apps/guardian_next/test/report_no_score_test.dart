import 'package:edaya_guardian_next/features/scolarite/models/grade_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fractional marks are displayed without integer truncation', () {
    final grade = GradeEntry.fromMaps(
      result: {'id': 'r', 'score': 12.75, 'designation': 'scored'},
      assessment: {'id': 'a', 'title': 'Quiz', 'periodId': 'p', 'maxScore': 20},
      subjectName: 'Math',
      periodName: 'Term',
    );
    expect(grade.scoreLabel, '12.75 / 20.00');
    expect(grade.designation, 'scored');
  });
}
