import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../fonts.dart';

/// Real requests need real time and a real HTTP client.
class LiveBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LiveBinding();
  await loadFonts();
  await testMain();
}
