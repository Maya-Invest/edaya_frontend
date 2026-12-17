import 'package:edaya_staff/common/models/record.dart';

import 'dataset_catalog.dart';

class SchoolInput {
  const SchoolInput({
    required this.name,
    this.shortName,
    required this.city,
    required this.country,
    required this.timeZone,
    this.financeCurrency,
    required this.academicYearStart,
    required this.academicYearEnd,
    required this.periodType,
    required this.periods,
  });

  factory SchoolInput.fromJson(Json json) => SchoolInput(
    name: json['name'],
    shortName: json['shortName'],
    city: json['city'],
    country: json['country'],
    timeZone: json['timeZone'],
    financeCurrency: json['financeCurrency'],
    academicYearStart: json['academicYearStart'],
    academicYearEnd: json['academicYearEnd'],
    periodType: json['periodType'],
    periods: rows(json['periods']).map(PeriodInput.fromJson).toList(),
  );

  final String name, city, country, timeZone;
  final String? shortName, financeCurrency;
  final String academicYearStart, academicYearEnd, periodType;
  final List<PeriodInput> periods;

  String get academicYearLabel {
    final year = RegExp(r'^\d{4}');
    final start = year.stringMatch(academicYearStart.trim());
    final end = year.stringMatch(academicYearEnd.trim());
    return start == null || end == null ? '' : '$start-$end';
  }

  Json toJson() => {
    'name': name,
    'shortName': ?shortName,
    'city': city,
    'country': country,
    'timeZone': timeZone,
    'financeCurrency': ?financeCurrency,
    'academicYearStart': academicYearStart,
    'academicYearEnd': academicYearEnd,
    'periodType': periodType,
    'periods': [for (final period in periods) period.toJson()],
  };
}

class PeriodInput {
  const PeriodInput({
    required this.label,
    required this.start,
    required this.end,
  });
  factory PeriodInput.fromJson(Json json) =>
      PeriodInput(label: json['label'], start: json['start'], end: json['end']);

  final String label, start, end;
  Json toJson() => {'label': label, 'start': start, 'end': end};
}

class LevelInput {
  const LevelInput({
    required this.gradeLevelId,
    required this.classCount,
    required this.capacity,
    this.classNamingMode = 'numerical',
  });
  factory LevelInput.fromJson(Json json) => LevelInput(
    gradeLevelId: json['gradeLevelId'],
    classCount: json['classCount'],
    capacity: json['capacity'],
    classNamingMode: json['classNamingMode'] ?? 'numerical',
  );

  final String gradeLevelId, classNamingMode;
  final int classCount, capacity;
  Json toJson() => {
    'gradeLevelId': gradeLevelId,
    'classCount': classCount,
    'capacity': capacity,
    'classNamingMode': classNamingMode,
  };
}

class StaffInput {
  const StaffInput({required this.email, required this.role, this.identifier});
  factory StaffInput.fromJson(Json json) => StaffInput(
    email: json['email'],
    role: json['role'],
    identifier: json['identifier'],
  );

  final String email, role;
  final String? identifier;
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@][^\s.@]*\.[^\s@]+$');
  bool get hasValidEmail => _emailPattern.hasMatch(email.trim());

  Json toJson() => {'email': email, 'role': role, 'identifier': ?identifier};
}

String? _trim(String? value) =>
    value == null || value.trim().isEmpty ? null : value.trim();

/// Draft serialization preserves edits. Only the Rust command is normalized.
Json buildProvisionPayload({
  required SchoolInput school,
  required DatasetChoice dataset,
  required List<String> templates,
  required List<LevelInput> levels,
  List<StaffInput> invites = const [],
  String? ownerIdentifier,
  String? creationInvitationId,
}) {
  final staff = [
    for (final invite in invites)
      if (invite.hasValidEmail && invite.role.isNotEmpty)
        {
          'email': invite.email.trim(),
          'role': invite.role,
          'identifier': ?_trim(invite.identifier),
        },
  ];
  return {
    'creationInvitationId': ?_trim(creationInvitationId),
    'ownerIdentifier': ?_trim(ownerIdentifier),
    'school': {
      'name': school.name.trim(),
      'shortName': ?_trim(school.shortName),
      'timeZone': school.timeZone.trim(),
      'financeCurrency': ?_trim(school.financeCurrency)?.toUpperCase(),
      'city': school.city.trim(),
      'country': school.country.trim(),
      'academicYearLabel': school.academicYearLabel,
      'academicYearStart': school.academicYearStart,
      'academicYearEnd': school.academicYearEnd,
      'periodType': school.periodType,
      'periods': [
        for (final period in school.periods)
          {...period.toJson(), 'label': period.label.trim()},
      ],
    },
    'structure': {
      'dataset': {'id': dataset.id, 'version': dataset.version},
      'templates': [...templates],
      'levels': [
        for (final level in levels)
          if (level.classCount >= 1 && level.gradeLevelId.trim().isNotEmpty)
            level.toJson(),
      ],
    },
    if (staff.isNotEmpty) 'invites': staff,
  };
}
