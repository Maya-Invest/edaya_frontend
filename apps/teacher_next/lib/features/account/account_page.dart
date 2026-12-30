import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart' as edaya;
import 'package:edaya_shared/edaya_shared.dart' hide AccountProfilePage;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/class_badge.dart';
import '../../design/components/sheet_body.dart';
import '../context/teacher_context_controller.dart';
import '../offline/teacher_outbox_controller.dart';
import '../signature/teacher_signature_page.dart';
import 'preference_rows.dart';
import 'teacher_portrait.dart';

/// Who is signed in, what is still to send, and how the app behaves.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final session = context.levit.find<AppSessionController>();
    final teacher = context.levit.find<TeacherContextController>();
    final user = session.user.value;
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final demo = DemoAccess.of(context)?.store != null;
    return TeacherPage(
      title: context.tr.accountTitle,
      child: MobilePage(
        storageKey: const PageStorageKey('account'),
        top: MobileOnFrame(
          child: Row(
            children: [
              const TeacherPortrait(radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teacher.teacherName.value ?? user?.name ?? '',
                      style: text.titleLarge?.copyWith(color: colors.onFrame),
                    ),
                    Text(
                      user?.email ?? '',
                      style: text.bodyMedium?.copyWith(
                        color: colors.onFrameMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        children: [
          const _SyncState(),
          const SizedBox(height: 16),
          MobileRows(
            children: [
              MobileRow(
                key: const ValueKey('account-profile'),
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
                key: const ValueKey('account-signature'),
                icon: Icons.draw_outlined,
                title: context.tr.teacherSignatureTitle,
                subtitle: words(
                  context,
                  'Celle qui figure sur vos bulletins',
                  'The one shown on your report cards',
                ),
                onTap: () => _openSignature(context),
              ),
            ],
          ),
          if (teacher.assignedClasses.value.isNotEmpty) ...[
            const SizedBox(height: 24),
            MobileSectionTitle(title: context.tr.assignments),
            MobileRows(
              children: [
                for (final c in teacher.assignedClasses.value)
                  MobileRow(
                    leading: ClassBadge(c.label),
                    title: _roles(context, teacher, c.id),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          MobileSectionTitle(title: context.tr.preferences),
          const PreferenceRows(),
          if (!demo && DeveloperSettingsConfig.enabled) ...[
            const SizedBox(height: 24),
            MobileSectionTitle(title: context.tr.developerSettings),
            const MobileCard(child: DevApiUrlSettings(compact: true)),
          ],
          const SizedBox(height: 24),
          if (demo)
            const DemoButton()
          else
            OutlinedButton.icon(
              key: const ValueKey('sign-out'),
              onPressed: () async {
                await session.signOut();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout),
              label: Text(context.tr.signOut),
            ),
        ],
      ),
    );
  });

  static String _roles(
    BuildContext context,
    TeacherContextController teacher,
    String classId,
  ) => teacher.assignments.value
      .where((a) => a.classGroupId == classId)
      .expand(
        (a) => [
          if (a.classSubjectId != null) a.subjectLabel,
          if (a.isHomeroom) context.tr.homeroomTeacher,
        ],
      )
      .toSet()
      .join(' · ');
}

/// Nothing to say when everything reached the school but that it did.
class _SyncState extends StatelessWidget {
  const _SyncState();

  @override
  Widget build(BuildContext context) => LWatch(() {
    final outbox = context.levit.find<TeacherOutboxController>();
    final summary = outbox.summary.value;
    final conflicts = outbox.conflicts.value;
    if (!summary.hasPending && conflicts.isEmpty) {
      return MobileNote(
        tone: MobileTone.success,
        icon: Icons.cloud_done_outlined,
        text: words(
          context,
          'Tout votre travail est enregistré à l’école.',
          'All your work has reached the school.',
        ),
      );
    }
    return TeacherOutboxSyncSummaryCard(
      summary: summary,
      conflicts: conflicts,
      onDiscardConflict: outbox.discardConflict,
      isSyncing: outbox.isBusy.value,
      onSyncNow: () => unawaited(outbox.syncPending()),
    );
  });
}

Future<void> _openSignature(BuildContext context) {
  final session = context.levit.find<AppSessionController>();
  final schoolClient = context.levit.find<SchoolClientFactory>();
  return showWorkspaceEditor<void>(
    context: context,
    title: context.tr.teacherSignatureTitle,
    builder: (_, _) =>
        TeacherSignaturePage(session: session, schoolClient: schoolClient),
  );
}

class AccountProfilePage extends StatelessWidget {
  const AccountProfilePage({super.key});

  @override
  Widget build(BuildContext context) => edaya.AccountProfilePage(
    embedded: true,
    portrait: const TeacherPortrait(radius: 40),
    confirmDiscard: confirmWorkspaceDiscard,
    onClose: () => closeWorkspaceSheet(context),
    onOpenSecurity: () => showWorkspaceEditor<void>(
      context: context,
      title: context.tr.accountSecurity,
      builder: (_, _) => const AccountSecurityPage(embedded: true),
    ),
    session: context.levit.find<AppSessionController>(),
    schoolClient: context.levit.find<SchoolClientFactory>(),
    onProfileSaved: (_) =>
        context.levit.find<TeacherContextController>().reloadContext(),
  );
}

/// The preferences alone, where a link or the settings route leads.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => const SheetBody(
    children: [PreferenceRows(), SizedBox(height: 16), _SyncState()],
  );
}
