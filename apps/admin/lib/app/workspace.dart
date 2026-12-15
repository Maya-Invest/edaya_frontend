import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'workspace_controller.dart';
import 'feature_view.dart';
import '../routing/routes.dart';
import '../features/overview/overview.dart';
import '../features/tenants/tenants.dart';
import '../features/operators/operators.dart';
import '../features/settings/settings.dart';
import '../features/integrations/integrations.dart';
import '../features/support/support.dart';
import '../features/activity/activity.dart';
import '../features/operations/operations.dart';
import '../features/account/account.dart';

class Workspace extends StatelessWidget {
  const Workspace(this.location, {super.key});
  final AdminLocation location;
  @override
  Widget build(BuildContext context) {
    final workspace = context.levit.find<AdminWorkspaceController>();
    final client = workspace.session.client;
    final query = AdminLocation(location.listUri, workspace.user);
    Widget page<C extends FeatureController>(
      C Function() create,
      FeatureView<C> Function() view,
    ) {
      return LScopedView<C>.put(
        create,
        scopeName: 'admin-${location.path}',
        args: [workspace, query.uri],
        builder: (_, controller) => FeaturePage<C>(
          controller,
          location,
          view,
          key: ObjectKey(controller),
        ),
      );
    }

    return switch (location.path) {
      '/' => page<OverviewController>(
        () => OverviewController(workspace, query, client),
        OverviewView.new,
      ),
      '/tenants' => page<TenantsController>(
        () => TenantsController(workspace, query, client),
        TenantsView.new,
      ),
      '/users' => page<OperatorsController>(
        () => OperatorsController(workspace, query, client),
        OperatorsView.new,
      ),
      '/settings' => page<SettingsController>(
        () => SettingsController(workspace, query, client),
        SettingsView.new,
      ),
      '/integrations' => page<IntegrationsController>(
        () => IntegrationsController(workspace, query, client),
        IntegrationsView.new,
      ),
      '/support' => page<SupportController>(
        () => SupportController(workspace, query, client),
        SupportView.new,
      ),
      '/activity' => page<ActivityController>(
        () => ActivityController(workspace, query, client),
        ActivityView.new,
      ),
      '/operations' => page<OperationsController>(
        () => OperationsController(workspace, query, client),
        OperationsView.new,
      ),
      '/account' => page<AccountController>(
        () => AccountController(workspace, query),
        AccountView.new,
      ),

      _ => throw StateError('Unknown Admin route'),
    };
  }
}
