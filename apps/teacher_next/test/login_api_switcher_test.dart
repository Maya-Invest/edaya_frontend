import 'package:edaya_teacher_next/features/login/login_page.dart';

import '../../../packages/edaya_shared/test/support/login_api_switcher.dart';

void main() {
  testLoginApiSwitcher(
    app: 'teacher-v2',
    login: const LoginPage(),
    registerRuntime: (_) {},
  );
}
