import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/widgets.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';

typedef Say = String Function(String en, String fr);

const _health = {'bloodType', 'allergies', 'emergencyProtocols'};

/// What a list of students can show beyond its usual columns.
Map<String, String> optionalColumns(BuildContext context) {
  final t = context.t;
  return {
    'sourceFullName': t('Supplied full name', 'Nom complet fourni'),
    'globalIdentifier': t('National identifier', 'Matricule national'),
    'gender': t('Gender', 'Sexe'),
    'birthdate': t('Birth date', 'Date de naissance'),
    'placeOfBirth': t('Place of birth', 'Lieu de naissance'),
    'nationality': t('Nationality', 'Nationalité'),
    'enrollmentDate': t('Entry date', 'Date d’entrée'),
    'accountState': t('Account', 'Compte'),
    'yearName': t('School year', 'Année scolaire'),
    if (context.can('STUDENT_READ')) ...{
      'placementStatus': t('Placement status', 'Statut d’affectation'),
      'isRepeating': t('Repeating', 'Redoublant'),
    },
    if (context.can('PARENT_READ'))
      'guardianContacts': t('Guardian contacts', 'Contacts des responsables'),
    if (context.can('STUDENT_HEALTH_READ')) ...{
      'bloodType': t('Blood type', 'Groupe sanguin'),
      'allergies': t('Allergies', 'Allergies'),
      'emergencyProtocols': t('Emergency instructions', 'Consignes d’urgence'),
    },
  };
}

String genderName(String? value, Say t) => switch (value) {
  'M' => t('Male', 'Masculin'),
  'F' => t('Female', 'Féminin'),
  null || '' => '—',
  final other => other,
};

String columnText(Json row, String key, Lang lang) => switch (key) {
  'gender' => genderName(row.opt('gender'), lang.t),
  'birthdate' || 'enrollmentDate' => row.opt(key) == null ? '—' : lang.date(row.day(key)),
  'accountState' =>
    row.opt('subjectId') == null ? lang.t('Not linked', 'Non lié') : lang.t('Linked', 'Lié'),
  'isRepeating' => switch (row[key]) {
    true => lang.t('Yes', 'Oui'),
    false => lang.t('No', 'Non'),
    _ => '—',
  },
  _ => row.opt(key) ?? '—',
};

/// Reads what the chosen columns need, for the students on this page. A part
/// this person may not read stays blank.
Future<List<Json>> withOptionalColumns(
  Workspace work,
  List<Json> records,
  Set<String> shown,
  Say t,
) async {
  if (records.isEmpty) return records;
  final result = {
    for (final row in records) row.id: {...row},
  };
  List<String> ids(String permission) => [
    for (final row in records)
      if (work.forStudent(permission, row.id, row.opt('classId'))) row.id,
  ];
  Future<void> part(
    bool wanted,
    String permission,
    Future<void> Function(List<String>) read,
  ) async {
    final allowed = wanted ? ids(permission) : const <String>[];
    if (allowed.isEmpty) return;
    try {
      await read(allowed);
    } catch (error) {
      if (!forbidden(error)) rethrow;
    }
  }

  await Future.wait([
    part(
      work.yearId != null && shown.any(const {'placementStatus', 'isRepeating'}.contains),
      'STUDENT_READ',
      (allowed) async {
        final (profiles, statuses) = await (
          work.client.studentAcademicYearProfiles.listAll({
            'schoolId': work.schoolId,
            'academicYearId': work.yearId,
            'studentId': {r'$in': allowed},
          }),
          work.client.placementStatuses.listAll({'schoolId': work.schoolId}),
        ).wait;
        final names = namesOf(statuses);
        for (final row in profiles) {
          result[row['studentId']]?.addAll({
            'isRepeating': row['isRepeating'],
            'placementStatus': names[row['placementStatusId']],
          });
        }
      },
    ),
    part(shown.contains('guardianContacts'), 'PARENT_READ', (allowed) async {
      final links = await work.client.guardianLinks.listAll({
        'studentId': {r'$in': allowed},
      });
      final people = {for (final link in links) link.s('guardianId')}.toList();
      if (people.isEmpty) return;
      final guardians = {
        for (final g in await work.client.guardians.listAll({
          'id': {r'$in': people},
        }))
          g.id: g,
      };
      for (final link in links) {
        final person = guardians[link['guardianId']];
        final student = result[link['studentId']];
        if (person == null || student == null) continue;
        final contact = [
          personName(person),
          ?person.opt('phone'),
          ?person.opt('alternativePhone'),
          ?person.opt('email'),
        ].join(' · ');
        student['guardianContacts'] = [?student.opt('guardianContacts'), contact].join('; ');
      }
    }),
    part(shown.any(_health.contains), 'STUDENT_HEALTH_READ', (allowed) async {
      for (final row in await work.client.studentHealthProfiles.listAll({
        'studentId': {r'$in': allowed},
      })) {
        result[row['studentId']]?.addAll({for (final key in _health) key: row[key]});
      }
    }),
  ]);
  return result.values.toList();
}
