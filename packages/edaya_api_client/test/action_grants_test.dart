import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> _targets(GrantScope scope) => switch (scope) {
  SchoolGrantScope() => {'kind': 'school'},
  AllGrantScope(:final grain) => {'kind': 'all', 'grain': grain.value},
  GradeLevelGrantScope(:final gradeLevelId) => {
    'kind': 'grade_level',
    'gradeLevelId': gradeLevelId,
  },
  SubjectGrantScope(
    :final gradeLevelId,
    :final classGroupId,
    :final subjectId,
  ) =>
    {
      'kind': 'subject',
      'gradeLevelId': gradeLevelId,
      'classGroupId': ?classGroupId,
      'subjectId': ?subjectId,
    },
  ClassGroupGrantScope(:final classGroupId) => {
    'kind': 'class_group',
    'classGroupId': classGroupId,
  },
  StudentGrantScope(:final studentId) => {
    'kind': 'student',
    'studentId': studentId,
  },
};

void main() {
  test('every scope grain is read with its own targets', () {
    final scopes = [
      {'kind': 'school'},
      for (final grain in GrantGrain.values)
        {'kind': 'all', 'grain': grain.value},
      {'kind': 'class_group', 'classGroupId': 'class'},
      {'kind': 'subject', 'gradeLevelId': 'grade', 'classGroupId': 'class'},
      {
        'kind': 'subject',
        'gradeLevelId': 'grade',
        'classGroupId': 'class',
        'subjectId': 'subject',
      },
      {'kind': 'grade_level', 'gradeLevelId': 'grade'},
      {'kind': 'subject', 'gradeLevelId': 'grade'},
      {'kind': 'subject', 'gradeLevelId': 'grade', 'subjectId': 'subject'},
      {'kind': 'student', 'studentId': 'student'},
    ];
    for (final scope in scopes) {
      expect(_targets(GrantScope.fromJson(scope)), scope);
    }
  });
  test(
    'rejects unknown and incomplete targets instead of widening a grant',
    () {
      for (final scope in [
        {'kind': 'legacy'},
        {'kind': 'class_subject', 'classGroupId': 'class'},
        {'kind': 'all', 'grain': 'class_subject'},
        {'kind': 'class_subject'},
        {'kind': 'class_group', 'classGroupId': ''},
        {'kind': 'activity', 'activityId': 'activity'},
        {'kind': 'activity', 'classGroupId': 'class'},
        {'kind': 'activity', 'classGroupId': 'class', 'activityId': 'activity'},
        {'kind': 'activity'},
        {'kind': 'all', 'grain': 'platform'},
        {
          'kind': 'subject',
          'gradeLevelId': 'grade',
          'classGroupId': 'class',
          'subjectId': null,
        },
        {'kind': 'school', 'classGroupId': 'class'},
      ]) {
        expect(() => GrantScope.fromJson(scope), throwsFormatException);
      }
    },
  );
  test(
    'retains action, provenance, academic year and validity in one grant',
    () {
      final grant = ActionGrant.fromJson({
        'permission': 'GRADE_MANAGE',
        'source': 'manual',
        'academicYearId': 'year',
        'scopes': [
          {
            'kind': 'subject',
            'gradeLevelId': 'grade',
            'classGroupId': 'class',
            'subjectId': 'subject',
          },
        ],
        'startsAt': '2026-01-01T00:00:00Z',
        'endsAt': '2026-12-31T00:00:00Z',
      });
      expect(grant.permission, 'GRADE_MANAGE');
      expect(grant.source, GrantSource.manual);
      expect(grant.academicYearId, 'year');
      expect(grant.startsAt, DateTime.utc(2026));
      expect(grant.endsAt, DateTime.utc(2026, 12, 31));
      expect((grant.scopes.single as SubjectGrantScope).subjectId, 'subject');
    },
  );
  test('does not accept the removed authorization snapshot contract', () {
    expect(
      () => EffectiveGrantsResponse.fromJson({
        'kind': 'teacher',
        'actorId': 'teacher',
        'schoolId': 'school',
        'assuranceLevel': 'standard',
      }),
      throwsA(isA<TypeError>()),
    );
  });
}
