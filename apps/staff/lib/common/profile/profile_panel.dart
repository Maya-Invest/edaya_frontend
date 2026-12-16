import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:flutter/services.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/common/profile/profile_facts.dart';

class ProfilePanel extends LScopedView<ProfileController> {
  const ProfilePanel(this.kind, this.id, {super.key});
  final Destination kind;
  final String id;
  @override
  List<Object?> get args => [kind, id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ProfileController>(
      () => ProfileController(scope.find<DirectoryController>(), kind, id),
    );
  }

  @override
  Widget buildView(BuildContext context, ProfileController controller) {
    final close = controller.directory.closeProfile;
    return Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width >= 1024
            ? MediaQuery.sizeOf(context).width / 2
            : double.infinity,
        child: CallbackShortcuts(
          bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
          child: FocusScope(
            autofocus: true,
            child: Material(
              color: context.colors.surface,
              child: Column(
                children: [
                  Row(
                    children: [
                      if (controller.hasOrigin)
                        BackButton(onPressed: controller.back),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(switch (kind) {
                            Destination.students => context.t(
                              'Fiche élève',
                              'Student profile',
                            ),
                            Destination.guardians => context.t(
                              'Fiche responsable',
                              'Guardian profile',
                            ),
                            Destination.teachers => context.t(
                              'Fiche enseignant',
                              'Teacher profile',
                            ),
                            _ => context.t(
                              'Fiche du personnel',
                              'Staff profile',
                            ),
                          }, style: context.type.titleSmall),
                        ),
                      ),
                      IconButton(
                        focusNode: controller.closeFocus,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        onPressed: close,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(id),
                      padding: EdgeInsets.all(context.inset),
                      child: result(
                        context,
                        controller,
                        (person) => ProfileFacts(person),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
