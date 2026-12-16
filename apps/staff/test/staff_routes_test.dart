import 'package:edaya_staff/features/staff/staff_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final mapping in {
    '/school/staff/user?q=Smith&modal=edit-profile':
        '/school/staff/user/profile?q=Smith&modal=edit-profile',
    '/configuration/staff?sort=role&sortDir=asc':
        '/school/staff?sort=role&sortDir=asc',
    '/configuration/staff/test%20person?q=Name':
        '/school/staff/test%20person/profile?q=Name',
    '/school/staff/user/assignments?q=Smith&sort=role':
        '/school/staff/user/permissions?q=Smith&sort=role',
    '/school/staff/assignments?obsolete=1': '/school/staff',
    '/configuration/roles/test%20person?old=true':
        '/school/staff/test%20person/profile',
    '/configuration/roles?q=old': '/school/staff',
  }.entries) {
    test('Staff redirect ${mapping.key}', () {
      final result = staffRedirect(Uri.parse(mapping.key));
      expect(result.toString(), mapping.value);
      expect(staffRedirect(result!), isNull);
    });
  }
}
