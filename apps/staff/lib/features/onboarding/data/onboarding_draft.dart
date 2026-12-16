import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/stub.dart'
    if (dart.library.js_interop) 'package:edaya_staff/services/browser.dart'
    as browser;
import '../school/school_calendar.dart';
import 'onboarding_service.dart';

const _legacyDataset = {'id': 'ci-general-secondary', 'version': '1.0.0'};
const _grades = {
  'gl-6': 'ci-college:6EME',
  'gl-5': 'ci-college:5EME',
  'gl-4': 'ci-college:4EME',
  'gl-3': 'ci-college:3EME',
  'gl-2nda': 'ci-lycee:2NDA',
  'gl-2': 'ci-lycee:2NDC',
  'gl-1era': 'ci-lycee:1ERA',
  'gl-1': 'ci-lycee:1ERC',
  'gl-1erd': 'ci-lycee:1ERD',
  'gl-tlea': 'ci-lycee:TLEA',
  'gl-t': 'ci-lycee:TLEC',
  'gl-tled': 'ci-lycee:TLED',
};

/// Keep the Svelte v8 wire format so an in-progress setup can survive cutover.
/// An identity always comes from the verified session, never a URL parameter.
class OnboardingDraft {
  OnboardingDraft(this.accountId);
  final String accountId;
  String get _key => 'edaya:onboarding:draft:$accountId';
  String get _attemptKey => 'edaya:onboarding:provision-attempt:$accountId';
  SchoolInput school = SchoolCalendar.defaults(DateTime.now());
  String? ownerIdentifier, invitationId, registeredSchoolId;
  int reached = 1;
  List<StaffInput> invites = [];
  List<LevelInput> levels = [];
  List<String> templates = [];
  ({String id, String version})? pin;
  ProvisionAttempt? attempt;
  bool committed = false;
  bool finished = false;
  bool get pendingInvitation =>
      invitationId?.isNotEmpty == true &&
      registeredSchoolId == null &&
      !finished;

  static Json? _read(String key) {
    for (final read in [browser.read, browser.readSession]) {
      try {
        final raw = read(key);
        if (raw != null) return jsonDecode(raw) as Json;
      } on Object {
        // Storage can be disabled independently or hold an interrupted write.
      }
    }
    return null;
  }

  static void _write(String key, Json? data) {
    final value = data == null ? null : jsonEncode(data);
    try {
      if (value == null) {
        browser.remove(key);
      } else {
        browser.write(key, value);
      }
    } on Object {
      // Private windows may allow only session storage.
    }
    try {
      browser.writeSession(key, value);
    } on Object {
      // The active controller still holds the current edit.
    }
  }

  factory OnboardingDraft.load(String accountId) {
    final empty = OnboardingDraft(accountId);
    return OnboardingDraft.restore(
      accountId,
      _read(empty._key),
      _read(empty._attemptKey),
    );
  }

  factory OnboardingDraft.restore(String accountId, Json? raw, Json? saved) {
    var draft = OnboardingDraft(accountId);
    if (raw != null && const {1, 3, 4, 5, 6, 7, 8}.contains(raw['version'])) {
      try {
        draft._hydrate(raw, legacy: raw['version'] < 8);
        draft.registeredSchoolId = raw['registeredSchoolId'];
        draft.finished = raw['wizardCompleted'] == true;
        draft.reached = (raw['maxReachedStep'] as int? ?? 1).clamp(1, 4);
      } on Object {
        draft = OnboardingDraft(accountId);
      }
    }
    if (saved != null && !draft.finished) {
      try {
        final payload =
            (saved['payload'] ?? jsonDecode(saved['fingerprint'])) as Json;
        final structure = Map<String, dynamic>.of(payload['structure'] as Json);
        if (structure['datasetSnapshot'] == null &&
            structure['templateSnapshots'] == null) {
          structure.remove('disciplineMappings');
          structure['dataset'] ??= _legacyDataset;
        }
        final attempt = ProvisionAttempt.fromJson({
          ...saved,
          'payload': {...payload, 'structure': structure},
        });
        if (draft.invitationId == null ||
            draft.invitationId == payload['creationInvitationId']) {
          draft.attempt = attempt;
          if (saved['committed'] == true) draft.recover();
        }
      } on Object {
        // A corrupt attempt is never sent to the backend.
      }
    }
    return draft;
  }

  void _hydrate(Json raw, {bool legacy = false}) {
    final schoolJson = raw['school'] as Json? ?? {};
    school = SchoolInput.fromJson({
      ...school.toJson(),
      ...schoolJson,
      'timeZone':
          schoolJson['timezone'] ?? schoolJson['timeZone'] ?? school.timeZone,
    });
    ownerIdentifier = raw['ownerIdentifier'];
    invitationId = raw['creationInvitationId'];
    invites = rows(
      raw['staffInvites'] ?? raw['invites'] ?? [],
    ).map(StaffInput.fromJson).toList();
    final structure = raw['structure'] as Json? ?? {};
    final dataset = legacy ? _legacyDataset : structure['dataset'] as Json?;
    pin = dataset == null
        ? null
        : (id: dataset['id'] as String, version: dataset['version'] as String);
    templates = legacy
        ? [
            for (final id in structure['models'] ?? [])
              if (id == 'college' || id == 'lycee') 'ci-$id',
          ]
        : List<String>.from(structure['templates'] ?? []);
    levels = [
      for (final row in rows(structure['levels'] ?? []))
        LevelInput.fromJson({
          ...row,
          'gradeLevelId': _grades[row['gradeLevelId']] ?? row['gradeLevelId'],
          'classCount': row['classCount'] ?? 0,
          'capacity': row['capacity'] ?? 30,
        }),
    ];
  }

  void recover() {
    _hydrate(attempt!.payload);
    registeredSchoolId = attempt!.schoolId;
    committed = true;
    reached = 4;
  }

  Json toJson() => {
    'version': 8,
    'updatedAt': DateTime.now().toUtc().toIso8601String(),
    'creationInvitationId': ?invitationId,
    'ownerIdentifier': ?ownerIdentifier,
    'registeredSchoolId': registeredSchoolId,
    'maxReachedStep': reached,
    'schoolStepSubmitted': reached >= 2,
    'structureStepSubmitted': reached >= 3,
    'staffStepSubmitted': reached >= 4,
    'wizardCompleted': finished,
    'school': {
      ...(school.toJson()..remove('timeZone')),
      'timezone': school.timeZone,
      'academicYearLabel': school.academicYearLabel,
      'periods': [
        for (final (i, p) in school.periods.indexed)
          {'id': 'period-$i', ...p.toJson()},
      ],
    },
    'structure': {
      'dataset': pin == null ? null : {'id': pin!.id, 'version': pin!.version},
      'templates': templates,
      'levels': [for (final level in levels) level.toJson()],
    },
    'staffInvites': [
      for (final (i, invite) in invites.indexed)
        {'id': 'invite-$i', ...invite.toJson()},
    ],
  };

  void save() {
    _write(_key, toJson());
    final current = attempt;
    _write(
      _attemptKey,
      current == null
          ? null
          : {
              'schoolId': current.schoolId,
              'requestId': current.requestId,
              'fingerprint': jsonEncode(current.payload),
              'submitted': true,
              'committed': committed,
              'bootstrapReady': false,
            },
    );
  }

  void finish() {
    finished = true;
    invitationId = null;
    attempt = null;
    _write(_attemptKey, null);
    _write(_key, null);
  }
}
