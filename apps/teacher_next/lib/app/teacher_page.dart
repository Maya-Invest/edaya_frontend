import 'dart:async';
import 'dart:math' as math;

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../features/context/teacher_context_controller.dart';
import 'words.dart';
import 'workspace_navigation.dart';

/// A page on the navy frame: its title, the class it is about and the way
/// back. [child] draws its own sheet, a [MobilePage] or a [MobileSheet].
class TeacherPage extends StatelessWidget {
  const TeacherPage({
    super.key,
    this.title = '',
    this.subtitle,
    this.header,
    this.parent = '/home',
    this.actions = const [],
    this.aboutClass = false,
    required this.child,
  });

  final String title;
  final String? subtitle;

  /// Replaces the title row.
  final Widget? header;

  /// Where back leads when nothing is underneath, as after a notification.
  final String parent;
  final List<Widget> actions;

  /// Whether the page follows the chosen class, which its header names and
  /// can change.
  final bool aboutClass;
  final Widget child;

  @override
  Widget build(BuildContext context) => BackButtonListener(
    onBackButtonPressed: () async {
      final router = GoRouter.of(context);
      if (ModalRoute.isCurrentOf(context) == false ||
          router.canPop() ||
          GoRouterState.of(context).uri.path == '/home') {
        return false;
      }
      await backFromWorkspace(context, fallback: parent);
      return true;
    },
    child: _RoomToRead(
      child: MobileFrame(
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            header ??
                LWatch(() {
                  final teacher = aboutClass
                      ? context.levit.find<TeacherContextController>()
                      : null;
                  final several = (teacher?.assignments.value.length ?? 0) > 1;
                  return MobileFrameTitle(
                    title: title,
                    subtitle: subtitle ?? teacher?.activeAssignment?.label,
                    onBack: () =>
                        unawaited(backFromWorkspace(context, fallback: parent)),
                    actions: [
                      ...actions,
                      if (several)
                        IconButton(
                          key: const ValueKey('change-class'),
                          tooltip: context.tr.classAndSubject,
                          onPressed: () => chooseContext(context),
                          icon: const Icon(Icons.swap_horiz),
                        ),
                    ],
                  );
                }),
            const _AccessNotice(),
          ],
        ),
        body: child,
      ),
    ),
  );
}

/// With large text a title, a list and its action can need more than a small
/// screen has. The page then keeps that height and scrolls as a whole.
class _RoomToRead extends StatelessWidget {
  const _RoomToRead({required this.child});

  final Widget child;

  static const _height = 372.0;

  @override
  Widget build(BuildContext context) {
    if (!mobileLargeText(context)) return child;
    final needed = MediaQuery.textScalerOf(context).scale(_height);
    return LayoutBuilder(
      builder: (context, screen) => SingleChildScrollView(
        primary: false,
        child: SizedBox(
          height: math.max(screen.maxHeight, needed),
          child: child,
        ),
      ),
    );
  }
}

/// Said after a link led to a record this teacher cannot open.
class _AccessNotice extends StatelessWidget {
  const _AccessNotice();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: GoRouter.of(context).routeInformationProvider,
    builder: (context, information, _) {
      final uri = information.uri;
      if (uri.queryParameters['notice'] != 'access') {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Semantics(
          container: true,
          liveRegion: true,
          child: MobileNote(
            tone: MobileTone.warning,
            icon: Icons.lock_outline,
            text: context.tr.thisRecordIsUnavailableOrYourAccessHas,
            action: words(context, 'Fermer', 'Close'),
            onAction: () {
              final query = {...uri.queryParameters}..remove('notice');
              Router.neglect(
                context,
                () => context.replace(
                  uri.replace(queryParameters: query).toString(),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}

/// Opens a page for one class. The pages of a class follow the chosen
/// assignment, so choosing comes first; the teacher never has to.
void openForClass(BuildContext context, String? assignmentId, String location) {
  if (assignmentId != null) {
    unawaited(
      context.levit.find<TeacherContextController>().selectAssignment(
        assignmentId,
      ),
    );
  }
  unawaited(context.push<void>(location));
}
