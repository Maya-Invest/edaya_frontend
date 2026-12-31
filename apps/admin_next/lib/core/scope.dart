import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'attention.dart';
import 'directory.dart';
import 'nav.dart';
import 'preferences.dart';
import 'session.dart';

/// Application services, found in the root scope.
extension Services on BuildContext {
  Session get session => levit.find<Session>();
  Nav get nav => levit.find<Nav>();
  Directory get directory => levit.find<Directory>();
  Preferences get preferences => levit.find<Preferences>();
  Attention get attention => levit.find<Attention>();
  Drafts get drafts => levit.find<Drafts>();
}

/// One lifetime for everything the pages share.
void configureServices(LevitScope scope, Session Function() session) {
  scope.put(Drafts.new);
  scope.put(Preferences.new);
  scope.put(Nav.new);
  final admitted = scope.put<Session>(session);
  scope.put(() => Directory(admitted));
  scope.put(() => Attention(admitted));
}
