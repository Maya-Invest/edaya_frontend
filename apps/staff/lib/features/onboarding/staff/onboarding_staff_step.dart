import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../data/onboarding_service.dart';
import 'onboarding_staff_controller.dart';

export 'onboarding_staff_controller.dart' show validStaffInvites;

class OnboardingStaffStep extends LScopedView<OnboardingStaffController> {
  const OnboardingStaffStep({
    super.key,
    required this.invites,
    this.ownerIdentifier,
    this.loginEmail,
    required this.onChanged,
    required this.onContinue,
    required this.onBack,
  });

  final List<StaffInput> invites;
  final String? ownerIdentifier, loginEmail;
  final void Function(List<StaffInput>, String?) onChanged;
  final VoidCallback onContinue, onBack;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<OnboardingStaffController>(
      () => OnboardingStaffController(
        invites,
        ownerIdentifier,
        loginEmail,
        onChanged,
        onContinue,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, OnboardingStaffController controller) {
    final c = controller;
    final t = context.t;
    final count = c.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Desk.maxForm),
            child: TextField(
              key: const ValueKey('staff-owner'),
              controller: c.owner,
              focusNode: c.ownerFocus,
              maxLength: 20,
              textInputAction: TextInputAction.next,
              decoration: _field(
                context,
                t('Votre matricule', 'Your staff ID'),
                c.ownerError,
                hint: t('Facultatif', 'Optional'),
              ),
              onChanged: c.editOwner,
            ),
          ),
        ),
        Text(
          t(
            'Invitez le personnel administratif par e-mail. Vous pourrez ajouter les enseignants plus tard dans l’espace Enseignants.',
            'Invite administrative staff by email. You can add teachers later in the Teachers section.',
          ),
          style: context.type.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        for (final (index, entry) in c.entries.indexed)
          _InviteRow(
            entry: entry,
            errors: c.errors(index),
            controller: c,
            index: index,
          ),
        Wrap(
          spacing: Desk.group,
          runSpacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('staff-add'),
              onPressed: c.add,
              icon: const Icon(Icons.add),
              label: Text(t('Ajouter un collègue', 'Add colleague')),
            ),
            if (count > 0)
              Text(
                count == 1
                    ? t('1 invitation prête', '1 invitation ready')
                    : t(
                        '$count invitations prêtes',
                        '$count invitations ready',
                      ),
                style: context.type.bodyMedium,
              ),
          ],
        ),
        const Divider(),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: Desk.related,
          runSpacing: Desk.related,
          children: [
            TextButton(onPressed: onBack, child: Text(t('Retour', 'Back'))),
            if (c.hasIncomplete)
              TextButton(
                key: const ValueKey('staff-skip-incomplete'),
                onPressed: () => c.submit(skipIncomplete: true),
                child: Text(
                  t('Ignorer les lignes incomplètes', 'Skip incomplete rows'),
                ),
              ),
            FilledButton(
              key: const ValueKey('staff-continue'),
              onPressed: c.submit,
              child: Text(
                c.entries.isEmpty
                    ? t('Passer cette étape', 'Skip this step')
                    : t('Continuer', 'Continue'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InviteRow extends LScopedView<StaffInviteFields> {
  _InviteRow({
    required this.entry,
    required this.index,
    required this.errors,
    required this.controller,
  }) : super(key: ValueKey(entry.id));
  final StaffEntry entry;
  final StaffErrors errors;
  final int index;
  final OnboardingStaffController controller;

  @override
  List<Object?> get args => [entry.id];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StaffInviteFields>(() => StaffInviteFields(entry.input));
  }

  @override
  Widget buildView(BuildContext context, StaffInviteFields fields) {
    final t = context.t;
    final id = entry.id;
    final number = index + 1;
    final remove = IconButton(
      key: ValueKey('staff-remove-$id'),
      tooltip: t('Retirer le collègue $number', 'Remove colleague $number'),
      onPressed: () => controller.remove(id),
      icon: const Icon(Icons.delete_outline, size: Desk.icon),
    );
    final email = TextField(
      key: ValueKey('staff-email-$id'),
      controller: fields.email,
      autocorrect: false,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      decoration: _field(context, t('E-mail', 'Email'), errors.email),
      onChanged: (value) => controller.edit(id, email: value),
    );
    final role = DropdownButtonFormField<String>(
      key: ValueKey('staff-role-$id'),
      initialValue: invitationRoles.contains(entry.input.role)
          ? entry.input.role
          : null,
      isExpanded: true,
      menuMaxHeight: Desk.maxForm,
      decoration: _field(context, t('Profil', 'Role'), errors.role),
      items: [
        for (final role in invitationRoles)
          DropdownMenuItem(
            value: role,
            child: Text(
              context.roleName(role)!,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => controller.edit(id, role: value),
    );
    final identifier = TextField(
      key: ValueKey('staff-id-$id'),
      controller: fields.identifier,
      maxLength: 20,
      textInputAction: TextInputAction.next,
      decoration: _field(
        context,
        t('Matricule', 'Staff ID'),
        errors.identifier,
        hint: t('Facultatif', 'Optional'),
      ),
      onChanged: (value) => controller.edit(id, identifier: value),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < Desk.railAt ||
            MediaQuery.textScalerOf(context).scale(14) > 16) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('Collègue $number', 'Colleague $number'),
                      style: context.type.titleMedium,
                    ),
                  ),
                  remove,
                ],
              ),
              email,
              role,
              identifier,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.inset,
          children: [
            Expanded(flex: 5, child: email),
            Expanded(flex: 4, child: role),
            Expanded(flex: 3, child: identifier),
            remove,
          ],
        );
      },
    );
  }
}

InputDecoration _field(
  BuildContext context,
  String label,
  StaffIssue? issue, {
  String? hint,
}) {
  final t = context.t;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    counterText: '',
    errorMaxLines: 5,
    errorText: switch (issue) {
      StaffIssue.email => t(
        'Saisissez un e-mail valide.',
        'Enter a valid email.',
      ),
      StaffIssue.owner => t(
        'Votre compte existe déjà.',
        'You already have access.',
      ),
      StaffIssue.duplicate => t('Adresse déjà saisie.', 'Email already added.'),
      StaffIssue.identifier => t(
        'Lettres et chiffres avec tirets internes uniquement.',
        'Use letters and digits with internal hyphens only.',
      ),
      StaffIssue.duplicateIdentifier => t(
        'Matricule déjà saisi.',
        'Staff ID already used.',
      ),
      StaffIssue.role => t('Choisissez un profil.', 'Choose a role.'),
      null => null,
    },
  );
}
