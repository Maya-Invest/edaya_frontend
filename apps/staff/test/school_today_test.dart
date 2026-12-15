import 'package:edaya_staff/common/models/school_today.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('school calendar changes at local midnight on both sides of UTC', () {
    final instant = DateTime.utc(2026, 12, 15, 4, 59, 59);
    expect(schoolDay('America/Toronto', at: instant), '2026-12-14');
    expect(
      schoolDay('America/Toronto', at: instant.add(const Duration(seconds: 1))),
      '2026-12-15',
    );
    expect(
      schoolDay('Asia/Tokyo', at: DateTime.utc(2026, 12, 14, 15)),
      '2026-12-15',
    );
    expect(schoolDay(null, at: instant), '2026-12-15');
  });
  test('summer daylight time and unknown configured zones', () {
    final instant = DateTime.utc(2026, 7, 2, 4);
    expect(schoolDay('America/Toronto', at: instant), '2026-07-02');
    expect(
      schoolDay(
        'America/Toronto',
        at: instant.subtract(const Duration(milliseconds: 1)),
      ),
      '2026-07-01',
    );
    expect(() => schoolDay('no-such-location', at: instant), throwsA(anything));
  });
}
