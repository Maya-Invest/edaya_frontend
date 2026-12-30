import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/workspace_shell.dart';

/// A page that takes its frame from the workspace, or brings its own bar when
/// it is shown outside it.
class PrototypeDetailScaffold extends StatelessWidget {
  const PrototypeDetailScaffold({
    super.key,
    this.title,
    this.titleWidget,
    required this.body,
    this.fallbackRoute = '/home',
  });

  final String? title;
  final Widget? titleWidget;
  final Widget body;
  final String fallbackRoute;

  static void popOrGo(BuildContext context, {required String fallbackRoute}) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(fallbackRoute);
  }

  @override
  Widget build(BuildContext context) {
    if (WorkspaceHost.present(context)) return body;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => popOrGo(context, fallbackRoute: fallbackRoute),
        ),
        toolbarHeight: WorkspacePageHeading.toolbarHeight(
          context,
          hasPicker: false,
        ),
        title:
            titleWidget ??
            WorkspacePageHeading.forAppBar(context, title: title ?? ''),
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}
