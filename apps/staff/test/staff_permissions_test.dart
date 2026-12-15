import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/staff/permissions/staff_permissions_controller.dart';
import 'package:edaya_staff/features/staff/permissions/staff_permission_editor_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_members_test.dart' show StaffFixture;

const path = '/school/staff/w/permissions';
const person = {'staffId': 'w', 'schoolId': 'one', 'academicYearId': 'y'};
const scope = {'kind': 'class_group', 'classGroupId': 'c'};

class AccessFixture extends StaffFixture {
  AccessFixture({bool auditOnly = false}) : super(access: true) {
    if (auditOnly) extraGrants.remove('ACCESS_CONTROL_MANAGE');
    responses['/core/authorization/permission-catalog'] = (_) async => {
      'items': [
        {
          'permission': 'STUDENT_READ',
          'staffAssignable': true,
          'scopePolicy': {
            'mode': 'resources',
            'allowedKinds': ['student', 'class_group'],
          },
        },
        {
          'permission': 'STAFF_READ',
          'staffAssignable': true,
          'scopePolicy': {'mode': 'none'},
        },
        {
          'permission': 'STAFF_MANAGE',
          'staffAssignable': false,
          'scopePolicy': {'mode': 'none'},
        },
      ],
    };
    responses['/core/entities/staff-permission-profiles/list'] = (_) async => [
      for (final id in ['Reader', 'Office'])
        {
          'id': id,
          'schoolId': 'one',
          'name': id,
          'permissions': ['STUDENT_READ'],
        },
    ];
    responses['/core/entities/staff-permission-profile-bindings/list'] =
        (_) async => [
          {
            'id': 'a',
            ...person,
            'profileId': 'Reader',
            'sortOrder': 0,
            'customScopes': [scope],
          },
          {'id': 'b', ...person, 'profileId': 'Office', 'sortOrder': 1},
        ];
    responses['/core/entities/staff-permission-scope-defaults/list'] =
        (_) async => [
          {
            'id': 's',
            ...person,
            'scopes': [scope],
          },
        ];
    responses['/core/entities/staff-permission-assignments/list'] = (_) async =>
        [
          {
            'id': 'e',
            ...person,
            'sourceProfileBindingId': 'a',
            'permission': 'STUDENT_READ',
            'scopes': [scope],
          },
        ];
    responses['/core/entities/staff-manual-permission-assignments/list'] =
        (_) async => [
          {
            'id': 'm',
            ...person,
            'permission': 'STAFF_READ',
            'status': 'active',
          },
        ];
    responses['/core/authorization/scope-selections/render'] = (_) async => {
      'scopes': [
        {'scope': scope, 'label': 'Grade 1', 'missing': false},
      ],
    };
    for (final key in [
      'assign-staff-permission',
      'remove-staff-permission',
      'configure-staff-permission-scope-defaults',
      'apply-staff-permission-profile',
      'remove-staff-permission-profile',
      'reorder-staff-permission-profiles',
    ]) {
      responses['/core/commands/$key'] = (r) async {
        final body = jsonDecode(r.body) as Json;
        commands.add((key, body));
        if (reject) throw StateError('test refusal');
        return {
          ...person,
          ...body,
          'resolution': {'changes': [], 'warnings': []},
        };
      };
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'permissions tab default scopes, priority, invalid target, rollback and boundaries',
    (tester) async {
      final f = AccessFixture()..reject = true;
      await f.open(tester, '$path?modal=remove-profile&modalTarget=unknown');
      final c = tester
          .element(find.text('Reader'))
          .levit
          .find<StaffPermissionsController>();
      expect(c.mode, isNull);
      expect(c.shadowed(c.data!.bindings.last, 'STUDENT_READ'), 'Reader');
      expect(c.effective(binding: 'a'), [scope]);
      expect(find.text('Grade 1'), findsWidgets);
      await c.move(0, -1);
      await c.move(1, 1);
      expect(f.commands, isEmpty);
      await c.move(1, -1);
      expect(c.failed, true);
      expect(c.data!.bindings.first['id'], 'a');
      expect(f.commands.single.$2['profileIds'], ['Office', 'Reader']);
      await f.close(tester);
    },
  );
  testWidgets('audit without manage cannot edit or reorder', (tester) async {
    final f = AccessFixture(auditOnly: true);
    await f.open(tester, '$path?modal=add-permission', width: 320);
    final c = tester
        .element(find.text('Reader'))
        .levit
        .find<StaffPermissionsController>();
    expect(c.mode, isNull);
    expect(c.manage, false);
    await c.move(1, -1);
    expect(f.commands, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'manual access validates dates and invalidates changed previews',
    (tester) async {
      final f = AccessFixture();
      await f.open(tester, '$path?modal=add-permission');
      final c = tester
          .element(find.byType(TextField).first)
          .levit
          .find<StaffPermissionEditorController>();
      c.choose('STAFF_MANAGE');
      expect(c.key, isNull);
      c.choose('STUDENT_READ');
      c.setScopes([scope]);
      c.start.text = '2026-09-01 09:00';
      c.end.text = '2026-09-01 08:00';
      await c.submit();
      expect(f.commands, isEmpty);
      c.end.text = '2026-10-01 08:00';
      await c.submit();
      expect(c.impact, isNotNull);
      expect(f.commands.single.$2['previewOnly'], true);
      c.choose('STAFF_READ');
      expect(c.impact, isNull);
      expect(c.command()!['customScopes'], []);
      await c.submit();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(f.commands.length, 3);
      expect(f.commands.last.$2.containsKey('previewOnly'), false);
      expect(f.commands.last.$2['useDefaultScopes'], false);
      await f.close(tester);
    },
  );
  for (final entry in {
    'default-scopes': 'configure-staff-permission-scope-defaults',
    'apply-profile&modalTarget=Reader': 'apply-staff-permission-profile',
    'remove-profile&modalTarget=Office': 'remove-staff-permission-profile',
    'delete-permission&modalTarget=m': 'remove-staff-permission',
  }.entries) {
    testWidgets('scoped action ${entry.key} at 200% type', (tester) async {
      final f = AccessFixture();
      await f.open(tester, '$path?modal=${entry.key}', width: 320);
      final c = tester
          .element(find.text('Annuler'))
          .levit
          .find<StaffPermissionEditorController>();
      if (!c.removing) {
        await c.submit();
        expect(c.impact, isNotNull);
        expect(f.commands.single.$2['previewOnly'], true);
        await tester.pumpAndSettle();
      }
      final button = find.text(
        c.removing ? 'Confirmer le retrait' : 'Enregistrer',
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(f.commands.last.$1, entry.value);
      expect(f.commands.last.$2.containsKey('previewOnly'), false);
      await f.close(tester);
    });
  }
}
