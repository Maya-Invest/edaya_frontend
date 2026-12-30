import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/shell.dart';
import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/crest.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../access/operators.dart';

class AccountController extends LevitController {
  AccountController(this.session);
  final Session session;

  late final security = lxAsyncComputed(() async {
    final result = await session.auth.security();
    if (result.error != null) throw result.error!;
    return (enabled: result.data!.totpEnabled, required: result.data!.totpRequired);
  }, isSensitive: true);
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<AccountController>.put(
    () => AccountController(context.session),
    builder: (context, c) {
      final operator = context.session.operator;
      if (operator == null) return const SizedBox.shrink();
      final status = c.security();
      final security = status.lastValue;
      return Workbench(
        title: context.t('My account', 'Mon compte'),
        scroll: true,
        body: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Avatar(label: operator.email, size: 48),
                          const SizedBox(width: Gap.lg),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(operator.email, style: context.type.titleLarge),
                                Text(
                                  context.t('Platform operator', 'Opérateur de la plateforme'),
                                  style: context.type.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.md),
                      if (status case LxError(:final error))
                        FailedState(
                          message: describeError(error, context.t),
                          retry: c.security.refresh,
                        )
                      else if (security == null)
                        const LoadingState()
                      else
                        Facts(labelWidth: 220, [
                          (
                            context.t('Authenticator app', 'Application d’authentification'),
                            security.enabled
                                ? StatusPill(context.t('On', 'Activée'), tone: Tone.ok)
                                : StatusPill(context.t('Off', 'Désactivée')),
                          ),
                          (
                            context.t('Required at sign-in', 'Obligatoire à la connexion'),
                            security.required ? context.t('Yes', 'Oui') : context.t('No', 'Non'),
                          ),
                        ]),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.lg),
                const Surface(child: PreferenceControls()),
                const SizedBox(height: Gap.lg),
                Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.t('What you can do', 'Ce que vous pouvez faire'),
                        style: context.type.titleMedium,
                      ),
                      const SizedBox(height: Gap.sm),
                      for (final code in orderedPermissions(context, operator.permissions))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(context.permission(code), style: context.type.bodyMedium),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
