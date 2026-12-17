import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/permission_profiles/permission_labels.dart';

const standardRoles = [
  'directeur',
  'deputy_director',
  'studies_director',
  'educateur',
  'cpe',
  'secretary',
  'accountant',
  'it_admin',
];

class StaffRecords {
  StaffRecords(this.school, this.source);
  final String school;
  final Json source;
  List<Json> _rows(String key) {
    final values = rows(source[key] ?? []);
    if (values.any((r) => r['schoolId'] != null && r['schoolId'] != school)) {
      throw ApiError(403, null);
    }
    return values;
  }

  late final _groups = {
    for (final g in _rows(
      source.containsKey('groups') ? 'groups' : 'classGroups',
    ))
      g['id']: g,
  };
  late final _offerings = {
    for (final g in _rows('classSubjects')) g['id']: g['subjectId'],
  };
  late final _subjects = {for (final g in _rows('subjects')) g['id']: g};
  late final _assignments = _rows('assignments');
  Json member(Json row) {
    if (row['schoolId'] != school) throw ApiError(403, null);
    final id = row['id'];
    final assigned = _assignments.where((a) => a['staffId'] == id);
    final groups = {
      for (final a in assigned)
        if (a['classGroupId'] != null) a['classGroupId'],
      for (final group in _groups.values)
        if (group['homeroomStaffId'] == id) group['id'],
    };
    final subjects = {
      for (final a in assigned)
        if (_subjects[_offerings[a['classSubjectId']]] case final Json subject)
          subject,
    };
    final owner =
        source['ownerSubjectId'] != null &&
        source['ownerSubjectId'] == row['subjectId'];
    return {
      ...row,
      'owner': owner,
      'role': owner ? 'owner' : (row['profileRole'] ?? 'staff'),
      'classes': [
        for (final id in groups) _groups[id]?['name'] ?? id,
      ].join('; '),
      'subjects': subjects.map((s) => s['name']).join('; '),
      'subjectKey': subjects.isEmpty
          ? ''
          : '${subjects.first['name']} ${subjects.first['shortName'] ?? ''}'
                .toLowerCase(),
      'responsibilities': assigned
          .map((a) => a['responsibility'])
          .whereType<String>()
          .toSet()
          .join('; '),
      'isActive': row['isActive'] ?? true,
    };
  }
}

extension StaffFields on StaffLabels {
  String staffField(String key) => switch (key) {
    'firstName' => t('Prénom', 'First name'),
    'lastName' => t('Nom de famille', 'Last name'),
    'role' => t('Fonction', 'Role'),
    'classes' => t('Classes', 'Classes'),
    'subjects' => t('Matières', 'Subjects'),
    'department' => t('Département', 'Department'),
    'identifier' => t('Identifiant', 'Identifier'),
    'phone' => t('Téléphone', 'Phone'),
    'email' => t('Courriel', 'Email'),
    'account' => t('Compte', 'Account'),
    'responsibilities' => t('Responsabilités', 'Responsibilities'),
    'permissions' => t('Validité des droits', 'Permission validity'),
    'isActive' => t('Statut', 'Status'),
    _ => key,
  };
  String department(Json person) {
    final String subject = person['subjectKey'] ?? '';
    return switch (person['role']) {
      'owner' ||
      'directeur' ||
      'deputy_director' ||
      'studies_director' => t('Direction', 'Leadership'),
      'educateur' || 'cpe' => t('Vie scolaire', 'Student life'),
      'secretary' || 'accountant' || 'it_admin' || 'staff' => 'Administration',
      _ when person['responsibilities'] == 'Mathematics' => t(
        'Sciences',
        'Science',
      ),
      _
          when RegExp(
            'english|anglais|espagnol|allemand|langue',
          ).hasMatch(subject) =>
        t('Langues', 'Languages'),
      _
          when RegExp('sport|eps|physique').hasMatch(subject) &&
              !RegExp('chimie|physics').hasMatch(subject) =>
        t('Sport', 'Sports'),
      _ when RegExp('art|musique|dessin').hasMatch(subject) => 'Arts',
      _
          when RegExp(
            'histoire|géographie|geography|humanities|français|literature|littér|lettre|french',
          ).hasMatch(subject) =>
        t('Lettres', 'Humanities'),
      _ => t('Sciences', 'Science'),
    };
  }

  String staffValue(Json person, String key) {
    if (key == 'role') return roleName(person['role']) ?? '—';
    if (key == 'department') return department(person);
    if (key == 'account') {
      return person['subjectId'] == null
          ? t('Non lié', 'Unlinked')
          : t('Lié', 'Linked');
    }
    if (key == 'isActive') return status(lifeCycle(person));
    if (key == 'permissions') {
      final list = rows(person[key] ?? []);
      final copy = PermissionLabels(language);
      return list.isEmpty
          ? '—'
          : [
              for (final row in list)
                [
                  copy.action(row['permission']),
                  row['status'],
                  [row['startsAt'] ?? '—', row['endsAt'] ?? '—'].join(' – '),
                ].join(' · '),
            ].join('; ');
    }
    return person[key]?.toString().trim().isNotEmpty == true
        ? person[key]
        : '—';
  }
}
