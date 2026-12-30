import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/guardian_words.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'account_controller.dart';
import 'preference_rows.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return const _LiveAccountPage();
    }
    return const _MockAccountPage();
  }
}

class _MockAccountPage extends LScopedView<StoreBoundController> {
  const _MockAccountPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;

    return _AccountView(
      initials: store.guardianInitials,
      name: store.guardianFullName,
      contact: MockStore.guardianEmail,
      signOut: OutlinedButton.icon(
        onPressed: () {
          store.signOut();
          context.go('/login');
        },
        icon: const Icon(Icons.logout),
        label: Text(context.tr.signOut),
      ),
    );
  }
}

class _LiveAccountPage extends LScopedView<AccountController> {
  const _LiveAccountPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AccountController>(
      () => AccountController(
        session: scope.find<AppSessionController>(),
        studentContext: scope.find<StudentContextController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, AccountController controller) =>
      _AccountView(
        initials: controller.initials,
        name: controller.displayName,
        contact: controller.email,
        signOut: DemoAccess.of(context)?.store != null
            ? const DemoButton()
            : OutlinedButton.icon(
                onPressed: () async {
                  await controller.signOut();
                  if (context.mounted) context.go('/login');
                },
                icon: const Icon(Icons.logout),
                label: Text(context.tr.signOut),
              ),
      );
}

class _AccountView extends StatelessWidget {
  const _AccountView({
    required this.initials,
    required this.name,
    required this.contact,
    required this.signOut,
  });

  final String initials, name, contact;
  final Widget signOut;

  @override
  Widget build(BuildContext context) => PrototypeDetailScaffold(
    title: context.tr.accountTitle,
    body: MobilePage(
      top: MobileOnFrame(
        child: Row(
          children: [
            PersonAvatar(initials: initials, radius: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: MobileColors.of(context).onFrame,
                    ),
                  ),
                  Text(
                    contact,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: MobileColors.of(context).onFrameMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      children: [
        MobileRows(
          children: [
            MobileRow(
              icon: Icons.person_outline,
              title: context.tr.accountProfileTitle,
              subtitle: words(
                context,
                'Coordonnées, notifications et sécurité',
                'Contact details, notifications and security',
              ),
              onTap: () => context.push('/account/profile'),
            ),
            MobileRow(
              icon: Icons.help_outline,
              title: words(context, 'Besoin d’aide ?', 'Need help?'),
              subtitle: words(
                context,
                'Écrire à l’école ou à un enseignant',
                'Write to the school or a teacher',
              ),
              onTap: () => context.push('/inbox'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        MobileSectionTitle(title: context.tr.preferences),
        const PreferenceRows(),
        if (DemoAccess.of(context)?.store == null &&
            DeveloperSettingsConfig.enabled) ...[
          const SizedBox(height: 24),
          MobileSectionTitle(title: context.tr.developerSettings),
          const MobileCard(child: DevApiUrlSettings(compact: true)),
        ],
        const SizedBox(height: 24),
        signOut,
      ],
    ),
  );
}
