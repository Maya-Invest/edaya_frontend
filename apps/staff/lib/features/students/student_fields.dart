import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';

const studentIdentityFields = [
  'sourceFullName',
  'globalIdentifier',
  'gender',
  'placeOfBirth',
  'nationality',
  'enrollmentDate',
];
const studentHealthFields = ['bloodType', 'allergies', 'emergencyProtocols'];

extension StudentLabels on StaffLabels {
  String studentField(String key) => switch (key) {
    'firstName' => t('Prénom', 'First name'),
    'lastName' => t('Nom', 'Last name'),
    'identifier' => t('Matricule', 'Identifier'),
    'sourceFullName' => t('Nom complet fourni', 'Supplied full name'),
    'globalIdentifier' => t('Matricule national', 'National identifier'),
    'gender' => t('Sexe', 'Gender'),
    'placeOfBirth' => t('Lieu de naissance', 'Place of birth'),
    'nationality' => t('Nationalité', 'Nationality'),
    'enrollmentDate' => t('Date d’entrée', 'School entry date'),
    'academicYear' => t('Année scolaire', 'Academic year'),
    'birthdate' => t('Date de naissance', 'Birth date'),
    'placementStatusLabel' => t('Statut de placement', 'Placement status'),
    'isRepeating' => t('Redoublement', 'Repeating'),
    'guardian' => t('Responsable', 'Guardian'),
    'guardianContacts' => t('Contacts des responsables', 'Guardian contacts'),
    'email' => t('Courriel', 'Email'),
    'accountState' => t('État du compte', 'Account status'),
    'bloodType' => t('Groupe sanguin', 'Blood type'),
    'allergies' => t('Allergies', 'Allergies'),
    'emergencyProtocols' => t('Protocoles d’urgence', 'Emergency protocols'),
    'attendance' => t('Présence', 'Attendance'),
    _ => key,
  };

  String studentValue(Json row, String key) {
    final dynamic value = key == 'guardian' ? row['guardianName'] : row[key];
    if (value == null || value == '') return '—';
    if (value is bool) return value ? t('Oui', 'Yes') : t('Non', 'No');
    if (key == 'birthdate' || key == 'enrollmentDate') {
      return SchoolDates.displayDate(
        value.toString().split('T').first,
        language,
      );
    }
    if (key == 'gender') {
      return value == 'M'
          ? t('Masculin', 'Male')
          : value == 'F'
          ? t('Féminin', 'Female')
          : value.toString();
    }
    if (key == 'attendance') return '$value%';
    if (value is List) return value.join(', ');
    return value.toString();
  }
}

/// Optional columns are fetched only on demand and scoped to the records
/// returned by the directory. A denied supplement never leaks an old value.
Future<List<Json>> studentColumns(
  Workspace work,
  List<Json> records,
  Set<String> visible,
) async {
  final result = {
    for (final row in records)
      row['id'] as String: <String, dynamic>{
        ...row,
        'academicYear': work.year?['name'],
      },
  };
  List<String> ids(String permission) => [
    for (final row in records)
      if (work.forStudent(permission, row['id'], row['classId']))
        row['id'] as String,
  ];
  Future<void> optional(Future<void> Function() read) async {
    try {
      await read();
    } on ApiError catch (error) {
      if (error.status != 403) rethrow;
    }
  }

  void check(Json row) {
    if (row['schoolId'] != null && row['schoolId'] != work.schoolId) {
      throw ApiError(403, null);
    }
  }

  if (work.yearId != null &&
      (visible.contains('placementStatusLabel') ||
          visible.contains('isRepeating'))) {
    await optional(() async {
      final allowed = ids('STUDENT_READ');
      if (allowed.isEmpty) return;
      final profiles = await work.client.studentAcademicYearProfiles.listAll({
        'schoolId': work.schoolId,
        'academicYearId': work.yearId,
        'studentId': {r'$in': allowed},
      });
      final statuses = visible.contains('placementStatusLabel')
          ? await work.client.placementStatuses.listAll({
              'schoolId': work.schoolId,
            })
          : <Json>[];
      for (final row in profiles) {
        check(row);
        if (!allowed.contains(row['studentId']) ||
            row['academicYearId'] != work.yearId) {
          continue;
        }
        result[row['studentId']]!.addAll({
          'isRepeating': row['isRepeating'],
          'placementStatusLabel': statuses
              .where(
                (s) =>
                    s['schoolId'] == work.schoolId &&
                    s['id'] == row['placementStatusId'],
              )
              .firstOrNull?['name'],
        });
      }
    });
  }
  if (visible.contains('guardianContacts')) {
    await optional(() async {
      final allowed = ids('PARENT_READ');
      if (allowed.isEmpty) return;
      final links = await work.client.guardianLinks.listAll({
        'studentId': {r'$in': allowed},
      });
      final people = links.map((r) => r['guardianId']).toSet();
      if (people.isEmpty) return;
      final guardians = await work.client.guardians.listAll({
        'id': {r'$in': people.toList()},
      });
      for (final link in links) {
        check(link);
        if (!allowed.contains(link['studentId'])) continue;
        final g = guardians
            .where(
              (r) =>
                  r['schoolId'] == work.schoolId &&
                  r['id'] == link['guardianId'],
            )
            .firstOrNull;
        if (g == null) continue;
        final contacts = [
          g['phone'],
          g['alternativePhone'],
          g['email'],
        ].whereType<String>().where((v) => v.isNotEmpty).join(' · ');
        final entry = result[link['studentId']]!;
        (entry['guardianContacts'] ??= <String>[]).add(
          [name(g), if (contacts.isNotEmpty) contacts].join(' · '),
        );
      }
    });
  }
  if (studentHealthFields.any(visible.contains)) {
    await optional(() async {
      final allowed = ids('STUDENT_HEALTH_READ');
      if (allowed.isEmpty) return;
      final health = await work.client.studentHealthProfiles.listAll({
        'studentId': {r'$in': allowed},
      });
      for (final row in health) {
        check(row);
        if (!allowed.contains(row['studentId'])) continue;
        for (final key in studentHealthFields.where(visible.contains)) {
          result[row['studentId']]![key] = row[key];
        }
      }
    });
  }
  return result.values.toList();
}
