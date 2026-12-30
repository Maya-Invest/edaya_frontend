import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/components/components.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'child_profile_controller.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../../app/child_context.dart';
import '../../app/guardian_words.dart';

class ChildProfilePage extends StatelessWidget {
  const ChildProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) return const _LiveChildProfilePage();
    final student = context.levit.find<MockStore>().activeStudent;
    return MobilePage(
      top: _Identity(
        name: student.fullName,
        initials: student.initials,
        detail: watchChildContext(context).detail,
      ),
      children: [
        MobileNote(
          icon: Icons.badge_outlined,
          text: words(
            context,
            'Photo et documents de l’enfant',
            'Child photo and documents',
          ),
        ),
      ],
    );
  }
}

class _LiveChildProfilePage extends LScopedView<ChildProfileController> {
  const _LiveChildProfilePage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ChildProfileController>(
      () => ChildProfileController(
        schoolClient: scope.find<SchoolClientFactory>(),
        studentContext: scope.find<StudentContextController>(),
        academicYear: scope.find<AcademicYearController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, ChildProfileController controller) {
    return PrototypeDetailScaffold(
      title: controller.student.value?.fullName ?? context.tr.studentProfile,
      body: switch (controller.dataStatus) {
        DataStatus.ready => _ChildProfileBody(controller: controller),
        DataStatus.loading => const MobilePage(
          children: [LinearProgressIndicator()],
        ),
        DataStatus.error => MobilePage(
          onRefresh: controller.load,
          children: [
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: controller.errorMessage.value,
              action: context.tr.retry,
              onAction: controller.load,
            ),
          ],
        ),
        DataStatus.empty => MobilePage(
          children: [MobileNote(text: context.tr.childProfileUnavailable)],
        ),
      },
    );
  }
}

class _ChildProfileBody extends StatelessWidget {
  const _ChildProfileBody({required this.controller});

  final ChildProfileController controller;

  @override
  Widget build(BuildContext context) => LWatch(() => content(context));

  Widget content(BuildContext context) {
    final student = controller.student.value;
    if (student == null) {
      return const SizedBox.shrink();
    }
    final decision = controller.decision.value;
    final own = controller.ownSubmission;
    final proposedUrl = own != null
        ? profilePhotoContentPath(own['attachmentId'] as String)
        : null;
    final papers = controller.leftoverPapers.value;

    final status = decision?['status'];
    final busy = controller.isSaving.value;
    return MobilePage(
      onRefresh: controller.load,
      top: _Identity(
        name: student.fullName,
        initials: student.initials,
        photoUrl: student.photoUrl,
        detail: watchChildContext(context).detail,
      ),
      children: [
        MobileSectionTitle(title: context.tr.photo),
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (controller.photoError.value.isNotEmpty) ...[
                Text(controller.photoError.value),
                TextButton(
                  onPressed: controller.retryPhoto,
                  child: Text(context.tr.retry),
                ),
              ] else if (decision == null)
                const LinearProgressIndicator()
              else if (status == 'pending') ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: MobileStatus(
                    tone: MobileTone.warning,
                    icon: Icons.hourglass_empty,
                    label: context.tr.childProfilePendingIndicator,
                  ),
                ),
                if (proposedUrl != null)
                  Center(
                    child: PersonAvatar(
                      initials: student.initials,
                      photoUrl: proposedUrl,
                      radius: 48,
                    ),
                  ),
                Text(context.tr.childProfilePending),
                if (own != null)
                  OutlinedButton(
                    onPressed: busy ? null : controller.withdrawPending,
                    child: Text(context.tr.childProfileWithdraw),
                  ),
              ] else ...[
                Text(
                  status == 'rejected'
                      ? context.tr.childProfileRejected(
                          (decision['reason'] as String?)?.trim().isNotEmpty ==
                                  true
                              ? decision['reason'] as String
                              : context.tr.childProfileRejectedNoReason,
                        )
                      : student.photoUrl == null
                      ? '${context.tr.childProfileNoPublished} ${context.tr.childProfileSubmitHint}'
                      : context.tr.childProfileSubmitHint,
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _pickAndSubmit(context),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    status == 'rejected'
                        ? context.tr.childProfileResubmit
                        : context.tr.childProfileSubmit,
                  ),
                ),
              ],
              if (controller.statusMessage.value.isNotEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(controller.statusMessage.value),
                ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        MobileSectionTitle(title: context.tr.documents),
        if (papers.isNotEmpty)
          MobileRows(
            children: [
              for (final paper in papers)
                MobileRow(
                  icon: Icons.description_outlined,
                  title: leftoverFamilyPaperLabel(
                    paper.templateKey,
                    context.tr,
                  ),
                  subtitle:
                      paper.number ??
                      documentStatusLabel(context.tr, paper.status),
                  trailing: paper.isDownloadable
                      ? QuietButtons(
                          child: DocumentActionButton(
                            label: words(context, 'Ouvrir', 'Open'),
                            run: () => controller.downloadLeftover(paper),
                          ),
                        )
                      : MobileStatus(
                          label: documentStatusLabel(context.tr, paper.status),
                        ),
                ),
            ],
          )
        else if (!controller.papersLoading.value &&
            controller.papersError.value.isEmpty)
          MobileNote(
            icon: Icons.description_outlined,
            text: words(
              context,
              'Aucun document scolaire pour cet élève.',
              'No school documents for this child.',
            ),
          ),
        if (controller.papersLoading.value)
          const LinearProgressIndicator()
        else if (controller.papersError.value.isNotEmpty)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: controller.papersError.value,
            action: context.tr.retry,
            onAction: controller.loadMorePapers,
          )
        else if (controller.nextCursor.value != null)
          TextButton(
            onPressed: controller.loadMorePapers,
            child: Text(context.tr.showMore),
          ),
      ],
    );
  }

  Future<void> _pickAndSubmit(BuildContext context) async {
    final scope = controller.selection;
    if (scope == null) return;
    final cap = await controller.portraitLimit();
    if (cap == null || !context.mounted || scope != controller.selection)
      return;
    final jpeg = await pickAndCropProfilePhoto(context, maxBytes: cap);
    if (jpeg == null || !context.mounted) {
      return;
    }
    await controller.submitPortrait(jpeg, expectedSelection: scope);
  }
}

class _Identity extends StatelessWidget {
  const _Identity({
    required this.name,
    required this.initials,
    required this.detail,
    this.photoUrl,
  });

  final String name, initials, detail;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        PersonAvatar(initials: initials, photoUrl: photoUrl, radius: 36),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MobileDisplay(
                child: Text(
                  name,
                  style: text.titleLarge?.copyWith(
                    fontSize: MobileText.title,
                    height: 1.2,
                    color: colors.onFrame,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                // Keep a school year such as 2026–2027 on one line.
                detail.replaceAll('–', '\u2060–\u2060'),
                style: text.bodyMedium?.copyWith(color: colors.onFrameMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
