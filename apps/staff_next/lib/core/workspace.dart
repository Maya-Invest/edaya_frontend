import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'clock.dart';
import 'json.dart';

class Membership {
  Membership(Json profile)
    : school = profile['schoolId'],
      actor = profile['actorId'],
      label = profile['schoolName'];
  final String school, actor, label;
}

class Workspace {
  Workspace(
    this.member,
    Json catalog,
    Json? year,
    this.grants,
    this.client,
    this.account,
    this.members,
  ) : catalog = {...catalog},
      year = year == null ? null : {...year};
  final Membership member;
  final Json catalog;
  final Json? year;
  final EffectiveGrantsResponse grants;
  final SchoolClient client;
  final AuthUser account;
  final List<Membership> members;
  String get schoolId => member.school;
  Json get school => catalog.obj('school');
  String? get currency => school.opt('financeCurrency');
  String? get timeZone => school.opt('timeZone') ?? school.opt('timezone');
  String? get yearId => year?['id'];

  /// Every money record belongs to one school and one year.
  Json get financeScope => {'schoolId': schoolId, 'academicYearId': yearId};
  List<Json> get periods =>
      rows(catalog['periods']).where((item) => item['academicYearId'] == yearId).toList();
  bool get canManageSchool =>
      can('WORKSPACE_ACCESS') &&
      scopes('ACCESS_CONTROL_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;

  // Rust binds owner grants to the signed-in subject for this school.
  bool get isSchoolOwner =>
      can('WORKSPACE_ACCESS') &&
      scopes(
        'ACCESS_CONTROL_MANAGE',
        source: GrantSource.owner,
      ).whereType<SchoolGrantScope>().isNotEmpty;

  Iterable<GrantScope> scopes(String permission, {GrantSource? source}) sync* {
    final now = clock();
    for (final grant in grants.grants) {
      if (grant.permission != permission ||
          (source != null && grant.source != source) ||
          (grant.academicYearId != null && grant.academicYearId != yearId) ||
          (grant.startsAt?.isAfter(now) ?? false) ||
          (grant.endsAt != null && !grant.endsAt!.isAfter(now))) {
        continue;
      }
      yield* grant.scopes;
    }
  }

  bool can(String permission) => scopes(permission).isNotEmpty;
  bool forStudent(String permission, String studentId, String? classId) => scopes(permission).any(
    (scope) => switch (scope) {
      SchoolGrantScope() => true,
      AllGrantScope(:final grain) =>
        grain == GrantGrain.student ||
            (grain == GrantGrain.classGroup && classId != null && classId.isNotEmpty),
      StudentGrantScope() => scope.studentId == studentId,
      ClassGroupGrantScope(:final classGroupId) => classGroupId == classId,
      _ => false,
    },
  );
}

List<Json> yearsFor(Json catalog, Membership member) {
  if (catalog['school']['id'] != member.school) {
    throw const FormatException('School changed');
  }
  return rows(catalog['years']).where((y) => y['schoolId'] == member.school).toList()
    ..sort((a, b) => (b['startDate'] as String).compareTo(a['startDate']));
}

typedef SchoolSelection = ({Membership member, String? year});
