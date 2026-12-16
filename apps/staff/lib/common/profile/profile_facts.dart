import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/widgets/heading.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/common/widgets/status_badge.dart';
import 'package:edaya_staff/common/profile/contacts.dart';

class ProfileFacts extends LView<ProfileController> {
  const ProfileFacts(this.person, {super.key});
  final Json person;
  @override
  Widget buildView(BuildContext context, ProfileController controller) {
    final t = context.t;
    final details = controller.details(person, context.labels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(name(person), style: context.type.headlineLarge),
            ),
            if (lifeCycle(person) != null) statusBadge(context, person),
          ],
        ),
        SelectionArea(
          child: LayoutBuilder(
            builder: (ctx, box) {
              final stacked =
                  box.maxWidth < 480 ||
                  MediaQuery.textScalerOf(ctx).scale(14) > 16;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.inset,
                children: [
                  for (final entry in details.visible.entries)
                    Flex(
                      direction: stacked ? Axis.vertical : Axis.horizontal,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: stacked ? Desk.micro : Desk.group,
                      children: [
                        SizedBox(
                          width: stacked ? null : 170,
                          child: Text(
                            entry.key,
                            style: context.type.bodyMedium!.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (stacked)
                          Text(entry.value)
                        else
                          Expanded(child: Text(entry.value)),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
        if (details.missing.isNotEmpty)
          Text(
            [
              t('Non renseigné', 'Not provided'),
              details.missing.join(', '),
            ].join(' · '),
            style: context.type.bodySmall!.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),

        if (controller.showContacts) ...[
          const Divider(height: 1),
          heading(context, Destination.guardians.title(context)),
          const Contacts(),
        ],
      ],
    );
  }
}
