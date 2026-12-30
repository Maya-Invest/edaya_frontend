import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'child_context.dart';
import 'guardian_words.dart';
import 'feature_roots.dart';

/// Marks pages whose frame, title and back button come from the workspace.
class WorkspaceHost extends InheritedWidget {
  const WorkspaceHost({super.key, required super.child});
  static bool present(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceHost>() != null;
  @override
  bool updateShouldNotify(WorkspaceHost oldWidget) => false;
}

/// Shown as a sheet over the page underneath, which keeps the frame.
bool _isSheet(String path) =>
    path == '/children' ||
    path == '/settings' ||
    path == '/account/profile' ||
    path.startsWith('/fees/fee/') ||
    path.startsWith('/fees/payment/') ||
    path.startsWith('/inbox/message/') ||
    RegExp(r'^/inbox/avis/[^/]+/[^/]+').hasMatch(path);

/// Whether a page follows the selected child. A conversation belongs to the
/// family and names its own child, who may be another one.
bool _aboutChild(String path) =>
    !path.startsWith('/account') && !path.startsWith('/inbox/conversation/');

String _title(BuildContext context, String path) =>
    path.startsWith('/inbox/avis')
    ? words(context, 'Votre avis', 'Your feedback')
    : path.startsWith('/inbox/conversation')
    ? words(context, 'Conversation', 'Conversation')
    : path.endsWith('/cahier')
    ? words(context, 'Cahier de texte', 'Logbook')
    : path.startsWith('/scolarite/progress')
    ? words(context, 'Programme', 'Curriculum')
    : path.startsWith('/scolarite')
    ? words(context, 'Résultats', 'Results')
    : path.startsWith('/calendar')
    ? words(context, 'Agenda', 'Calendar')
    : path.startsWith('/fees')
    ? words(context, 'Frais', 'Fees')
    : path.startsWith('/inbox')
    ? words(context, 'Messages', 'Messages')
    : path.startsWith('/session')
    ? words(context, 'Cours', 'Lesson')
    : path == '/child'
    ? words(context, 'Dossier de l’enfant', 'Child record')
    : path.startsWith('/account')
    ? words(context, 'Mon profil', 'My profile')
    : words(context, 'Détails', 'Details');

class WorkspaceShell extends StatelessWidget {
  const WorkspaceShell({super.key, required this.child, required this.uri});
  final Widget child;
  final Uri uri;

  /// Every page currently open, oldest first.
  static List<String> _open(BuildContext context) {
    final matches = GoRouter.of(
      context,
    ).routerDelegate.currentConfiguration.matches;
    return [
      for (final match in matches)
        if (match is ShellRouteMatch)
          for (final page in match.matches) page.matchedLocation
        else
          match.matchedLocation,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final open = _open(context);
    final path =
        open.where((page) => !_isSheet(page)).lastOrNull ??
        (_isSheet(uri.path) ? '/home' : uri.path);
    final home = path == '/home';
    return WorkspaceHost(
      child: PopScope(
        canPop: home || context.canPop(),
        onPopInvokedWithResult: (popped, _) {
          if (!popped) context.go(FeatureRoots.parentOf(path));
        },
        child: MobileFrame(
          header: home
              ? ChildContextCard(path: path)
              : LWatch(
                  () => MobileFrameTitle(
                    title: _title(context, path),
                    subtitle: !_aboutChild(path) || path == '/child'
                        ? null
                        : watchChildContext(context).child?.name,
                    onBack: () => context.canPop()
                        ? context.pop()
                        : context.go(FeatureRoots.parentOf(path)),
                    actions: [
                      if (_aboutChild(path)) ChildContextButton(path: path),
                    ],
                  ),
                ),
          body: child,
        ),
      ),
    );
  }
}

class GuardianSheetPage extends Page<Object?> {
  const GuardianSheetPage({
    super.key,
    required this.child,
    required this.title,
    this.named = false,
  });
  final Widget child;
  final String title;

  /// The content opens with its own title; [title] only says what it is.
  final bool named;
  @override
  Route<Object?> createRoute(BuildContext context) =>
      ModalBottomSheetRoute<Object?>(
        settings: this,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (context) {
          final page = ModalRoute.of(context)!.settings as GuardianSheetPage;
          return WorkspaceHost(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Material's own handle takes 48 pixels; the close button
                  // is the accessible way out.
                  ExcludeSemantics(
                    child: Container(
                      width: 32,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.outline.withValues(alpha: .5),
                        borderRadius: BorderRadius.circular(MobileCorner.bar),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              page.title,
                              style: page.named
                                  ? Theme.of(
                                      context,
                                    ).textTheme.labelLarge?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    )
                                  : Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: words(context, 'Fermer', 'Close'),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Flexible(child: page.child),
                ],
              ),
            ),
          );
        },
      );
}
