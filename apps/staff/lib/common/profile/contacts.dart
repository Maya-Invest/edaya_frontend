import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/profile/contacts_controller.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';

class Contacts extends LScopedView<ContactsController> {
  const Contacts({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ContactsController>(
      () => ContactsController(scope.find<ProfileController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, ContactsController controller) {
    return result(
      context,
      controller,
      (people) => Column(
        children: [
          if (people.isEmpty)
            Text(context.t('Aucun responsable lié', 'No linked guardians')),
          for (final person in people)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(name(person)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => controller.openGuardian(person),
            ),
        ],
      ),
    );
  }
}
