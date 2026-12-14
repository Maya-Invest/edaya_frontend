import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/widgets/components.dart';
import '../../shared/localization/labels.dart';
import '../../app/preferences.dart';

class AccountController extends FeatureController {
  AccountController(super.workspace, super.location);

  @override
  Future<Json> read(LevitTaskContext task) async {
    final result = await workspace.session.auth.security();
    if (result.error != null) throw result.error!;
    return result.data!.toJson();
  }
}

class AccountView extends FeatureView<AccountController> {
  @override
  List<Widget> content(Json data) => [
    Panel(
      children: [
        heading(user.email),
        Text(
          '${t('Authenticator enabled', 'Application d’authentification activée')} · ${label(s, data['totpEnabled'])}',
        ),
        Text(
          '${t('Authenticator required', 'Application d’authentification obligatoire')} · ${label(s, data['totpRequired'])}',
        ),
        row(preferences(s)),
        ApiSettings(s),
      ],
    ),
  ];
}
