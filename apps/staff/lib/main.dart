import 'package:flutter/widgets.dart';
import 'services/stub.dart'
    if (dart.library.js_interop) 'services/browser.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';

import 'package:edaya_staff/router/staff_router.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  LevitFlutter.ensureInitialized();
  StaffRouter? router;
  useStaffUrls(() => router?.address, () => router?.session.work);
  runApp(
    LScope(
      name: 'staff',
      configure: (scope) {
        configureStaff(scope);
        router = scope.find<StaffRouter>();
      },
      child: const StaffApp(),
    ),
  );
}
