import 'package:edaya_shared/edaya_shared.dart';
import 'package:go_router/go_router.dart';

import 'teacher_notification_targets.dart';

import 'package:levit_flutter/levit_flutter.dart';

/// Routes the user after they open a push notification in the teacher app.
void handleTeacherNotificationOpened(LevitScope scope, RemoteMessage message) {
  if (scope.isClosing || scope.isDisposed) return;
  final navigation = scope.find<ConversationNotificationNavigation>();
  final session = scope.find<AppSessionController>();
  if (navigation.handle(
    message,
    session: session,
    kind: 'teacher',
    onReady: (path) {
      if (!scope.isClosing && !session.isClosed)
        scope.find<GoRouter>().go(path);
    },
  )) {
    return;
  }

  final link = parseNotificationDeepLink(message);
  if (link == null) {
    return;
  }

  final path = resolveTeacherNotificationPath(link);
  if (path == null) {
    return;
  }

  scope.find<GoRouter>().go(path);
}
