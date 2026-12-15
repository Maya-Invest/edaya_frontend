import 'dart:convert';

import 'package:edaya_staff/features/onboarding/data/onboarding_draft.dart';
import 'package:edaya_staff/features/onboarding/data/onboarding_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pin = (id: 'ci-general-secondary', version: '1.0.0');
  test(
    'Svelte v7 migrates calendar, models, grades and pending invitations',
    () {
      final draft = OnboardingDraft.restore('user', {
        'version': 7,
        'creationInvitationId': 'invite',
        'ownerIdentifier': 'DIR-1',
        'maxReachedStep': 10,
        'school': {'name': 'School', 'timezone': 'Africa/Abidjan'},
        'structure': {
          'models': ['college', 'lycee'],
          'levels': [
            {'gradeLevelId': 'gl-6', 'classCount': 3},
          ],
        },
        'staffInvites': [
          {'email': 'test@example.test', 'role': 'cpe'},
        ],
      }, null);
      expect(draft.pendingInvitation, isTrue);
      expect(draft.reached, 4);
      expect(draft.school.timeZone, 'Africa/Abidjan');
      expect(draft.pin, pin);
      expect(draft.templates, ['ci-college', 'ci-lycee']);
      expect(draft.levels.single.gradeLevelId, 'ci-college:6EME');
      expect(draft.levels.single.capacity, 30);
      expect(draft.invites.single.role, 'cpe');
      final restored = OnboardingDraft.restore(
        'user',
        jsonDecode(jsonEncode(draft.toJson())),
        null,
      );
      expect(restored.school.toJson(), draft.school.toJson());
      expect(restored.invites.single.email, 'test@example.test');
      expect(restored.ownerIdentifier, 'DIR-1');
      expect(restored.pin, pin);
    },
  );

  test(
    'recovery uses committed values and ignores edits after a lost response',
    () {
      final original = OnboardingDraft('user')..invitationId = 'initial';
      final payload = buildProvisionPayload(
        school: original.school,
        dataset: const DatasetChoice(
          id: 'ci-general-secondary',
          version: '1.0.0',
          countryCode: 'CI',
          label: 'Collège',
          isDefault: true,
        ),
        templates: ['ci-college'],
        levels: [
          const LevelInput(
            gradeLevelId: 'ci-college:6EME',
            classCount: 1,
            capacity: 30,
          ),
        ],
        creationInvitationId: 'initial',
        ownerIdentifier: 'ORIGINAL',
      );
      final attempt = ProvisionAttempt.create(payload);
      final legacyStructure =
          Map.of(payload['structure'] as Map<String, dynamic>)
            ..remove('dataset')
            ..['disciplineMappings'] = [];
      final saved = {
        'schoolId': attempt.schoolId,
        'requestId': attempt.requestId,
        'fingerprint': jsonEncode({...payload, 'structure': legacyStructure}),
      };
      original.ownerIdentifier = 'CHANGED';
      final pending = OnboardingDraft.restore('user', original.toJson(), saved);
      expect(pending.attempt!.matches(payload), isTrue);
      expect(pending.attempt!.requestId, attempt.requestId);
      expect(pending.ownerIdentifier, 'CHANGED');
      final committed = OnboardingDraft.restore('user', original.toJson(), {
        ...saved,
        'committed': true,
      });
      expect(committed.registeredSchoolId, attempt.schoolId);
      expect(committed.reached, 4);
      expect(committed.ownerIdentifier, 'ORIGINAL');
      expect(committed.pendingInvitation, isFalse);
      committed.finish();
      expect(committed.invitationId, isNull);
      expect(committed.attempt, isNull);
    },
  );

  test('malformed or unrelated attempts cannot authorize a new setup', () {
    final fresh = OnboardingDraft('user')..invitationId = 'new';
    final old = ProvisionAttempt.create({
      'school': fresh.school.toJson(),
      'structure': <String, dynamic>{},
      'creationInvitationId': 'other',
    });
    for (final saved in [
      old.toJson(),
      {'requestId': 'broken'},
    ]) {
      final restored = OnboardingDraft.restore('user', fresh.toJson(), {
        ...saved,
        'committed': true,
      });
      expect(restored.attempt, isNull);
      expect(restored.committed, isFalse);
      expect(restored.invitationId, 'new');
    }
    expect(
      OnboardingDraft.restore('user', {
        'version': 9,
        'creationInvitationId': 'other',
      }, null).pendingInvitation,
      isFalse,
    );
  });
}
