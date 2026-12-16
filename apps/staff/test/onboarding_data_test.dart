import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Rust implements Transport {
  final requests = <(String, String, Object?)>[];
  Object response = _status;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    requests.add((method, path, options?.body));
    if (response is ApiError) throw response;
    return response as T;
  }
}

const _status = <String, dynamic>{
  'wizardCompleted': true,
  'maxReachedStep': 4,
  'schoolStepSubmitted': true,
  'structureStepSubmitted': true,
};
const _choice = DatasetChoice(
  id: 'ci-general-secondary',
  version: '1.0.0',
  countryCode: 'CI',
  label: 'Collège',
  isDefault: true,
);
const _school = SchoolInput(
  name: ' Collège ',
  shortName: '  ',
  city: ' Abidjan ',
  country: 'CI',
  timeZone: 'Africa/Abidjan',
  financeCurrency: ' xof ',
  academicYearStart: '2026-09-01',
  academicYearEnd: '2027-06-30',
  periodType: 'semester',
  periods: [
    PeriodInput(label: '  S1 ', start: '2026-09-01', end: '2026-12-20'),
    PeriodInput(label: 'S2', start: '2027-01-05', end: '2027-06-30'),
  ],
);
const _level = LevelInput(
  gradeLevelId: 'ci-college:6EME',
  classCount: 1,
  capacity: 40,
);

Json _payload([List<StaffInput> invites = const []]) => buildProvisionPayload(
  school: _school,
  dataset: _choice,
  templates: const ['ci-college'],
  levels: const [
    _level,
    LevelInput(gradeLevelId: 'unused', classCount: 0, capacity: 50),
  ],
  ownerIdentifier: ' P-1 ',
  creationInvitationId: 'invitation',
  invites: invites,
);

void main() {
  late _Rust rust;
  late OnboardingService service;
  setUp(() {
    rust = _Rust();
    service = OnboardingService(SchoolClient(rust));
  });

  test(
    'selected human profile can read progress and explicitly complete',
    () async {
      rust.response = {
        ..._status,
        'maxReachedStep': 2,
        'wizardCompleted': false,
        'structureStepSubmitted': false,
      };
      final status = await service.accountStatus();
      expect(status!.schoolStepSubmitted, isTrue);
      expect(status.maxReachedStep, 2);
      expect(status.structureStepSubmitted, isFalse);
      expect(status.wizardCompleted, isFalse);
      expect(rust.requests.single, (
        'GET',
        '/core/onboarding/account-status',
        null,
      ));
      rust.response = _status;
      expect((await service.completeWizard()).wizardCompleted, isTrue);
      expect(rust.requests.last.$1, 'POST');
      expect(rust.requests.last.$2, '/core/onboarding/complete-wizard');
      expect(rust.requests.last.$3, {'maxReachedStep': 4});
    },
  );

  test(
    'denied status is absent, outages and invalid steps never count as progress',
    () async {
      for (final code in [401, 403]) {
        rust.response = ApiError(code, null);
        expect(await service.accountStatus(), isNull);
        await expectLater(service.completeWizard(), throwsA(isA<ApiError>()));
      }
      rust.response = ApiError(503, null);
      await expectLater(service.accountStatus(), throwsA(isA<ApiError>()));
      rust.response = {..._status, 'maxReachedStep': 5};
      await expectLater(service.accountStatus(), throwsFormatException);
    },
  );

  test(
    'versioned catalog resolves subject references and sorts levels and chapters',
    () async {
      rust.response = {
        'datasets': [_choice.toJson()],
      };
      final choice = (await service.listDatasets()).single;
      expect(choice.toJson(), _choice.toJson());
      expect(rust.requests.single.$2, '/core/onboarding/datasets');
      rust.response = {
        'id': choice.id,
        'version': choice.version,
        'disciplines': [
          {'code': 'MATH', 'name': 'Mathematics'},
        ],
        'subjectCategories': [
          {'code': 'SCI', 'name': 'Science'},
        ],
        'gradeScales': [
          {
            'code': '20',
            'name': 'Out of 20',
            'ranges': [
              {'minScore': 0, 'maxScore': 10, 'label': 'Below'},
              {'minScore': 10, 'maxScore': 20, 'label': 'Pass'},
            ],
          },
        ],
        'templates': [
          {
            'id': 'ci-college',
            'label': 'Collège',
            'description': 'Lower secondary',
            'gradeLevels': [
              {
                'id': 'next',
                'name': 'Next',
                'shortLabel': 'N',
                'order': 2,
                'subjects': [],
              },
              {
                'id': _level.gradeLevelId,
                'name': 'Sixième',
                'shortLabel': '6e',
                'order': 1,
                'reportModules': [
                  {'order': 2, 'name': 'Science', 'code': 'S'},
                  {'order': 1, 'name': 'Languages', 'code': 'L'},
                ],
                'gradingPolicy': {'gradeScaleCode': '20', 'passThreshold': 10},
                'subjects': [
                  {
                    'code': 'M',
                    'name': 'Maths',
                    'shortName': 'Math',
                    'reportModuleCode': 'S',
                    'reportOrder': 1,
                    'coefficient': 3,
                    'isOptional': false,
                    'disciplineCode': 'MATH',
                    'categoryCode': 'SCI',
                    'chapters': [
                      {'title': 'Second', 'order': 2},
                      {'title': 'First', 'order': 1},
                    ],
                  },
                ],
              },
            ],
          },
        ],
      };
      final catalog = await service.getDataset(choice.id, choice.version);
      expect(
        rust.requests.last.$2,
        '/core/onboarding/datasets/ci-general-secondary/1.0.0',
      );
      final level = catalog.templates.single.gradeLevels.first;
      expect(level.id, _level.gradeLevelId);
      final subject = level.subjects.single;
      expect(subject.matters, ['First', 'Second']);
      expect(subject.disciplineName, 'Mathematics');
      expect(subject.categoryName, 'Science');
      expect(subject.shortName, 'Math');
      expect(subject.moduleName, 'Science');
      expect(level.modules.keys, ['Languages', 'Science']);
      expect(level.modules['Science']!.single, subject);
      expect(level.grading!.name, 'Out of 20');
      expect(level.grading!.passThreshold, 10);
      expect(level.grading!.ranges.first.inclusiveMax, isFalse);
      expect(level.grading!.ranges.last.inclusiveMax, isTrue);
      expect(level.className(0, 'numerical'), '6e 1');
      expect(level.className(9, 'alphabetical'), '6e J');
      expect(level.className(10, 'alphabetical'), '6e 11');
      await expectLater(
        service.getDataset(choice.id, '2.0.0'),
        throwsFormatException,
      );
      await expectLater(
        service.getDataset('..', '1.0.0'),
        throwsFormatException,
      );
      expect(rust.requests, hasLength(3));
    },
  );

  test(
    'draft preserves edits, Rust payload normalizes and excludes inactive rows',
    () {
      const invite = StaffInput(
        email: ' test@example.test ',
        role: 'secretary',
        identifier: ' ID-2 ',
      );
      expect(SchoolInput.fromJson(_school.toJson()).toJson(), _school.toJson());
      expect(LevelInput.fromJson(_level.toJson()).toJson(), _level.toJson());
      expect(StaffInput.fromJson(invite.toJson()).toJson(), invite.toJson());
      final body = _payload(const [
        invite,
        StaffInput(email: '', role: 'secretary'),
      ]);
      expect(body['school']['name'], 'Collège');
      expect(body['school']['financeCurrency'], 'XOF');
      expect(body['school']['academicYearLabel'], '2026-2027');
      expect(body['school']['periods'][0]['label'], 'S1');
      expect(body['school'].containsKey('shortName'), isFalse);
      expect(body['structure']['dataset'], {
        'id': _choice.id,
        'version': _choice.version,
      });
      expect(body['structure']['levels'], [_level.toJson()]);
      expect(body['ownerIdentifier'], 'P-1');
      expect(body['creationInvitationId'], 'invitation');
      expect(body['invites'], [
        {
          'email': 'test@example.test',
          'role': 'secretary',
          'identifier': 'ID-2',
        },
      ]);
      expect(_payload().containsKey('invites'), isFalse);
    },
  );

  test(
    'immutable command survives reload and edits without changing retry identity',
    () async {
      final payload = _payload();
      final attempt = ProvisionAttempt.create(payload);
      expect(attempt.schoolId, isNot(attempt.requestId));
      expect(
        attempt.matches(Map.fromEntries(payload.entries.toList().reversed)),
        isTrue,
      );
      payload['school']['name'] = 'Edited';
      expect(attempt.matches(payload), isFalse);
      expect(attempt.payload['school']['name'], 'Collège');
      final next = ProvisionAttempt.create(payload, schoolId: attempt.schoolId);
      expect(next.schoolId, attempt.schoolId);
      expect(next.requestId, isNot(attempt.requestId));
      expect(
        () => ProvisionAttempt.create(payload, schoolId: 'bad'),
        throwsFormatException,
      );
      expect(
        () => ProvisionAttempt.fromJson({...attempt.toJson(), 'requestId': ''}),
        throwsFormatException,
      );
      rust.response = ApiError(503, null);
      await expectLater(service.provision(attempt), throwsA(isA<ApiError>()));
      expect(rust.requests, hasLength(1));
      final restored = ProvisionAttempt.fromJson(
        jsonDecode(jsonEncode(attempt.toJson())),
      );
      restored.payload['structure']['levels'].clear();
      expect(restored.matches(_payload()), isTrue);
      rust.response = {
        'schoolId': attempt.schoolId,
        'yearId': 'year',
        'periodId': 'period',
        'structure': null,
        'staff': {'invitedCount': 0, 'permissionAssignmentsEnsured': 0},
        'status': _status,
        'phases': [],
        'replayed': true,
      };
      final result = await service.provision(restored);
      expect(result.replayed, isTrue);
      expect(result.invitedCount, 0);
      expect(result.status.wizardCompleted, isTrue);
      expect(rust.requests, hasLength(2));
      for (final (method, path, body) in rust.requests) {
        expect(method, 'POST');
        expect(path, '/core/onboarding/provision');
        expect(body, {
          ..._payload(),
          'schoolId': attempt.schoolId,
          'requestId': attempt.requestId,
        });
      }
      rust.response = {'schoolId': 'another'};
      await expectLater(service.provision(attempt), throwsFormatException);
    },
  );
}
