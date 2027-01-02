import 'package:edaya_teacher_v2/app/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a pupil is written as the school lists write it', () {
    expect(
      pupilName({'firstName': 'Naomi', 'lastName': 'Akobran'}),
      'Akobran Naomi',
    );
    expect(pupilName({'firstName': null, 'lastName': ' Koné '}), 'Koné');
    expect(pupilName({'firstName': '', 'lastName': null}), '');
  });

  test('a name is found in any order, without accents', () {
    expect(nameHas('Koné Amina', 'amina kone'), isTrue);
    expect(nameHas('Koné Amina', 'kon am'), isTrue);
    expect(nameHas('Koné Amina', ''), isTrue);
    expect(nameHas('Koné Amina', 'kone awa'), isFalse);
  });
}
