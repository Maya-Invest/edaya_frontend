import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../design/edaya.dart';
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
        Row(
          spacing: Desk.inset,
          children: [
            Icon(
              Icons.account_circle_outlined,
              color: Theme.of(context).colorScheme.primary,
              size: Desk.generous,
            ),
            Expanded(child: heading(user.email)),
          ],
        ),
        const Divider(height: 1),
        for (final (text, key) in [
          (
            t(
              'Authenticator enabled',
              'Application d’authentification activée',
            ),
            'totpEnabled',
          ),
          (
            t(
              'Authenticator required',
              'Application d’authentification obligatoire',
            ),
            'totpRequired',
          ),
        ])
          Row(
            children: [
              Expanded(child: Text(text)),
              const SizedBox(width: Desk.inset),
              Text(
                label(s, data[key]),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
      ],
    ),
    Panel(
      children: [
        heading(t('Preferences', 'Préférences')),
        ...preferences(s, labeled: true),
      ],
    ),
    Align(alignment: Alignment.centerLeft, child: ApiSettings(s)),
  ];
}
