import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_teacher_next/features/auth/session_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'issuer change removes old teacher selections and preserves demo data',
    () async {
      const url = 'https://staging.api.edayaplus.com';
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'edaya_auth_renewal_origin_v1': url,
        'edaya_auth_renewal_v1': 'old',
      });
      final storage = SessionStorage();
      final prefs = await SharedPreferences.getInstance();
      // Written by earlier versions of the app.
      const year = 'teacher_academic_year_id';
      const assignment = 'teacher_assignment_id';
      await prefs.setString('demo_$year', 'demo');
      await prefs.setString(year, 'old');
      await prefs.setString(assignment, 'old');
      const key = 'teacher_v2.assignment.teacher_v2.class.school.user.year';
      await storage.writeClassSelection(key, 'old');
      await storage.restoreInto(AuthClient(baseUrl: url));
      expect(prefs.getString(assignment), isNull);
      expect(await storage.readClassSelection(key), isNull);
      expect(prefs.getString(year), isNull);
      expect(prefs.getString('demo_$year'), 'demo');
    },
  );
}
