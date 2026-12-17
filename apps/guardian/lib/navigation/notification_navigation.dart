import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:go_router/go_router.dart';

import '../features/context/student_context_controller.dart';
import '../features/inbox/inbox_routes.dart';

import 'package:levit_flutter/levit_flutter.dart';

/// Routes the user after they open a push notification in the guardian app.
void handleGuardianNotificationOpened(LevitScope scope, RemoteMessage message) {
  if (scope.isClosing || scope.isDisposed) return;
  final navigation = scope.find<ConversationNotificationNavigation>();
  final session = scope.find<AppSessionController>();
  if (navigation.handle(
    message,
    session: session,
    kind: 'guardian',
    onReady: (path) {
      if (!scope.isClosing && !session.isClosed)
        scope.find<GoRouter>().go(path);
    },
  )) {
    return;
  }
  if (!session.isAuthenticated) {
    return;
  }

  final link = parseNotificationDeepLink(message);
  if (link == null) {
    return;
  }

  final router = scope.find<GoRouter>();
  final studentId = message.data['studentId'];
  if (studentId != null && studentId.isNotEmpty) {
    final students = scope.find<StudentContextController>();
    unawaited(students.selectStudent(studentId));
  }

  final path = link.path == '/child-profile' ? '/child' : link.path;
  const supported = {'/child', '/inbox', '/fees', '/calendar', '/scolarite'};
  if (!supported.contains(path) && !path.startsWith('/inbox')) {
    router.go('/inbox');
    return;
  }

  if (path == '/inbox/message' || path.startsWith('/inbox/message')) {
    final deliveryId = link.deliveryId;
    if (deliveryId == null || deliveryId.isEmpty) {
      router.go('/inbox');
      return;
    }
    router.go(inboxMessagePath(deliveryId));
    return;
  }

  router.go(path);
}
