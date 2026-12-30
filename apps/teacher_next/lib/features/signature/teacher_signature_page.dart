import '../../app/workspace_navigation.dart';
import 'dart:typed_data';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/components/action_bar.dart';
import '../../design/components/sheet_body.dart';
import 'signature_editor_page.dart';
import 'signature_encode.dart';
import 'teacher_signature_controller.dart';

/// School-scoped teacher signature management, opened from the teacher profile.
class TeacherSignaturePage extends LScopedView<TeacherSignatureController> {
  const TeacherSignaturePage({
    super.key,
    required this.session,
    required this.schoolClient,
  });
  final AppSessionController session;
  final SchoolClientFactory schoolClient;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherSignatureController>(
        () => TeacherSignatureController(
          session: session,
          schoolClient: schoolClient,
        ),
      );

  Future<void> _edit(
    BuildContext context,
    TeacherSignatureController controller,
    ImageSource? source,
  ) async {
    final key = controller.sessionKey;
    try {
      Uint8List? bytes;
      if (source != null) {
        final picked = await ImagePicker().pickImage(source: source);
        if (picked == null ||
            !context.mounted ||
            controller.sessionKey != key) {
          return;
        }
        if (await picked.length() > teacherSignatureSourceMaxBytes) {
          throw const FormatException('SIGNATURE_IMAGE_INVALID');
        }
        bytes = await picked.readAsBytes();
      }
      if (!context.mounted || controller.sessionKey != key) return;
      final decoded = bytes == null ? null : decodeSignatureImage(bytes);
      final result = await showWorkspaceEditor<Uint8List>(
        context: context,
        title: context.tr.teacherSignatureTitle,
        builder: (_, finish) => SignatureEditorPage(
          session: session,
          identity: key,
          source: decoded,
          onComplete: finish,
        ),
      );
      if (result != null && context.mounted && controller.sessionKey == key) {
        controller.setDraft(result);
      }
    } catch (_) {
      if (context.mounted && controller.sessionKey == key) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr.teacherSignatureImageError)),
        );
      }
    }
  }

  Future<void> _remove(
    BuildContext context,
    TeacherSignatureController controller,
  ) async {
    final key = controller.sessionKey;
    final confirmed = await showWorkspaceEditor<bool>(
      context: context,
      title: context.tr.teacherSignatureRemove,
      fitContent: true,
      builder: (context, finish) => SheetBody(
        children: [
          Text(context.tr.teacherSignatureRemoveConfirm),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => finish(true),
            child: Text(context.tr.teacherSignatureRemove),
          ),
          TextButton(
            onPressed: () => finish(false),
            child: Text(context.tr.cancel),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted && key == controller.sessionKey) {
      await controller.remove();
    }
  }

  @override
  Widget buildView(
    BuildContext context,
    TeacherSignatureController controller,
  ) {
    controller.identity.value;
    final image = controller.draft.value ?? controller.currentImage.value;
    final busy = controller.saving.value || controller.loading.value;
    return PopScope(
      canPop: controller.draft.value == null && !busy,
      onPopInvokedWithResult: (popped, _) async {
        if (popped || busy || controller.confirmingClose) return;
        controller.confirmingClose = true;
        final discard = await confirmWorkspaceDiscard(context);
        if (!context.mounted) return;
        controller.confirmingClose = false;
        if (!discard) return;
        controller.discardDraft();
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          closeWorkspaceSheet(context);
        }
      },
      child: !controller.available
          ? SheetBody(
              children: [
                MobileNote(
                  icon: Icons.draw_outlined,
                  text: context.tr.accountProfileUnavailable,
                ),
              ],
            )
          : _view(context, controller, image, busy),
    );
  }

  Widget _view(
    BuildContext context,
    TeacherSignatureController controller,
    Uint8List? image,
    bool busy,
  ) {
    final tr = context.tr;
    final drafted = controller.draft.value != null;
    return SheetForm(
      action: drafted
          ? ActionPair(
              secondary: OutlinedButton(
                onPressed: busy ? null : controller.discardDraft,
                child: Text(tr.teacherSignatureDiscard),
              ),
              primary: FilledButton(
                key: const ValueKey('signature-save'),
                onPressed: busy ? null : controller.save,
                child: Text(tr.save),
              ),
            )
          : FilledButton.icon(
              key: const ValueKey('signature-draw'),
              onPressed: busy ? null : () => _edit(context, controller, null),
              icon: const Icon(Icons.draw_outlined),
              label: Text(tr.teacherSignatureDraw),
            ),
      children: [
        Text(tr.teacherSignatureUsage),
        if (controller.loading.value) const LinearProgressIndicator(),
        if (image != null)
          Semantics(
            label: tr.teacherSignaturePreview,
            image: true,
            child: DecoratedBox(
              // Signed on paper, whatever the theme.
              decoration: BoxDecoration(
                color: EdayaTokens.lightCard,
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(MobileCorner.surface),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Image.memory(image, height: 120, fit: BoxFit.contain),
              ),
            ),
          )
        else if (!controller.loading.value)
          MobileNote(icon: Icons.draw_outlined, text: tr.teacherSignatureEmpty),
        if (drafted)
          MobileNote(
            tone: MobileTone.warning,
            icon: Icons.edit_outlined,
            text: tr.teacherSignatureDraft,
          ),
        if (controller.error.value.isNotEmpty)
          MobileNote(
            tone: MobileTone.error,
            icon: Icons.error_outline,
            text: controller.error.value,
            action: drafted ? null : tr.retry,
            onAction: busy ? null : controller.load,
          ),
        if (controller.message.value.isNotEmpty)
          MobileNote(
            tone: MobileTone.success,
            icon: Icons.check_circle_outline,
            text: controller.message.value,
          ),
        MobileRows(
          children: [
            if (drafted)
              MobileRow(
                icon: Icons.draw_outlined,
                title: tr.teacherSignatureDraw,
                onTap: busy ? null : () => _edit(context, controller, null),
              ),
            MobileRow(
              icon: Icons.photo_library_outlined,
              title: tr.teacherSignatureChooseImage,
              onTap: busy
                  ? null
                  : () => _edit(context, controller, ImageSource.gallery),
            ),
            MobileRow(
              icon: Icons.camera_alt_outlined,
              title: tr.teacherSignatureTakePhoto,
              onTap: busy
                  ? null
                  : () => _edit(context, controller, ImageSource.camera),
            ),
            if (controller.currentAttachmentId.value != null)
              MobileRow(
                icon: Icons.delete_outline,
                iconColor: Theme.of(context).colorScheme.error,
                title: tr.teacherSignatureRemove,
                onTap: busy ? null : () => _remove(context, controller),
              ),
          ],
        ),
      ],
    );
  }
}
