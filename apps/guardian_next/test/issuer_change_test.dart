import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_guardian_next/features/auth/session_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'issuer change removes old guardian selections and preserves demo data',
    () async {
      const url = 'https://staging.api.edayaplus.com';
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'edaya_auth_renewal_origin_v1': url,
        'edaya_auth_renewal_v1': 'old',
      });
      final storage = SessionStorage();
      final demo = SessionStorage(prefix: 'demo_');
      await demo.writeAcademicYearId('demo');
      await storage.writeAcademicYearId('old');
      await storage.writeActiveStudentId('old');
      await storage.writeAcademicYearIdForSchool('school', 'old');
      await storage.restoreInto(AuthClient(baseUrl: url));
      expect(await storage.readActiveStudentId(), isNull);
      expect(await storage.readAcademicYearIdForSchool('school'), isNull);
      expect(await storage.readAcademicYearId(), isNull);
      expect(await demo.readAcademicYearId(), 'demo');
    },
  );
}
