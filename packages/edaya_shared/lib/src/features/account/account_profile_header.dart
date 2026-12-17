import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';

import 'account_profile_data.dart';

class AccountProfileHeader extends StatelessWidget {
  const AccountProfileHeader({
    super.key,
    required this.session,
    required this.schoolClient,
    this.onTap,
  });

  final AppSessionController session;
  final api.SchoolClient Function() schoolClient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final grants = session.grants.value;
    if (grants == null) return _content(context, null);
    return LScopedView<_HeaderController>.put(
      () => _HeaderController(
        loadAccountContactProfile(
          schoolClient(),
          kind: grants.kind,
          actorId: grants.actorId,
        ),
      ),
      key: ValueKey((
        session.user.value?.id,
        grants.schoolId,
        grants.kind,
        grants.actorId,
      )),
      builder: (context, controller) => controller.profile.value.when(
        onWaiting: () => const Center(child: CircularProgressIndicator()),
        onSuccess: (data) => _content(context, data),
        onError: (_, _) => _content(context, null),
      ),
    );
  });

  Widget _content(BuildContext context, AccountContactProfile? profile) {
    final loginEmail = session.user.value?.email ?? context.tr.unknownUser;
    final displayName = profile?.fullName.isNotEmpty == true
        ? profile!.fullName
        : loginEmail;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            PersonAvatar(
              name: displayName,
              initials: profile?.initials ?? '?',
              photoUrl: profile?.photoUrl,
              radius: 28,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile?.email?.isNotEmpty == true
                        ? profile!.email!
                        : loginEmail,
                  ),
                  if (profile?.phone?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(profile!.phone!),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderController extends LevitController {
  _HeaderController(Future<AccountContactProfile> read) {
    profile = lxFuture(read).asReadable;
  }
  late final LxReadable<LxStatus<AccountContactProfile>> profile;
}
