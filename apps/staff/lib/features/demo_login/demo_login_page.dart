import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/demo_login/demo_login_controller.dart';
import 'package:edaya_staff/features/login/login_controller.dart';
import 'package:edaya_staff/features/login/login_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

export 'demo_login_controller.dart' show demoLoginEnabled, demoLoginPath;

class DemoLoginPage extends LScopedView<DemoLoginController> {
  const DemoLoginPage({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<DemoLoginController>(
      () => DemoLoginController(scope.find<StaffRouter>()),
    );
  }

  @override
  Widget buildView(BuildContext context, DemoLoginController controller) {
    if (!demoLoginEnabled) return const LoginPage();
    final account = controller.selection;
    return StaffLoginFrame(
      child: account == null ? const _AccountPicker() : _AccountForm(account),
    );
  }
}

class _AccountPicker extends LView<DemoLoginController> {
  const _AccountPicker();

  @override
  Widget buildView(BuildContext context, DemoLoginController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.t('Comptes de démonstration', 'Demo accounts'),
            style: context.type.headlineLarge,
          ),
        ),
        const SizedBox(height: Desk.related),
        Text(
          context.t(
            'Choisissez un membre du personnel, puis vérifiez son adresse avec un code.',
            'Choose a staff member, then verify their email with a code.',
          ),
        ),
        const SizedBox(height: Desk.section),
        for (final account in DemoAccount.values) ...[
          const Divider(height: 1),
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => controller.choose(account),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                child: Row(
                  spacing: Desk.inset,
                  children: [
                    ExcludeSemantics(
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: context.colors.primaryContainer,
                        foregroundColor: context.colors.onPrimaryContainer,
                        child: FittedBox(
                          child: Padding(
                            padding: const EdgeInsets.all(Desk.micro),
                            child: Text(
                              account.initials,
                              style: context.type.labelLarge,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.micro,
                        children: [
                          Text(
                            account.fullName,
                            style: context.type.titleSmall,
                          ),
                          Text(
                            context.roleName(account.role)!,
                            style: context.type.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: context.colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const Divider(height: 1),
        const SizedBox(height: Desk.group),
        Text(
          context.t(
            'Pour un compte enseignant, utilisez l’application Enseignant.',
            'For a teacher account, use the Teacher app.',
          ),
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Desk.related),
        TextButton(
          onPressed: controller.exit,
          child: Text(context.t('Retour à la connexion', 'Back to sign in')),
        ),
      ],
    );
  }
}

class _AccountForm extends LScopedView<StaffLoginController> {
  const _AccountForm(this.account);
  final DemoAccount account;

  @override
  List<Object?> get args => [account];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StaffLoginController>(
      () => StaffLoginController(
        scope.find<StaffSession>(),
        defaultEmail: account.email,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, StaffLoginController controller) {
    final picker = context.levit.find<DemoLoginController>();
    final canLeave = picker.canLeave(controller);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LoginConnectionNotice(),
        PasswordlessLoginForm(
          controller: controller,
          subtitle: '${account.fullName} · ${context.roleName(account.role)}',
        ),
        const SizedBox(height: Desk.related),
        TextButton(
          onPressed: canLeave ? () => picker.changeAccount(controller) : null,
          child: Text(context.t('Changer de compte', 'Choose another account')),
        ),
        TextButton(
          onPressed: canLeave ? () => picker.exit(controller) : null,
          child: Text(context.t('Retour à la connexion', 'Back to sign in')),
        ),
      ],
    );
  }
}
