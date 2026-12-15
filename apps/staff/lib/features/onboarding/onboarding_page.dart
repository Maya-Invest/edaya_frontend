import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'data/onboarding_service.dart';
import 'onboarding_controller.dart';
import 'onboarding_review.dart';
import 'school/onboarding_school_step.dart';
import 'staff/onboarding_staff_step.dart';
import 'structure/onboarding_structure_step.dart';

class OnboardingPage extends LScopedView<OnboardingController> {
  const OnboardingPage({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<OnboardingController>(
      () => OnboardingController(
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, OnboardingController controller) {
    final c = controller;
    final t = context.t;
    final labels = [
      t('Établissement', 'School'),
      t('Classes', 'Classes'),
      t('Équipe', 'Team'),
      t('Vérification', 'Review'),
    ];
    final compact =
        MediaQuery.sizeOf(context).width < Desk.phone ||
        MediaQuery.textScalerOf(context).scale(14) > 16;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          controller: c.scroll,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Desk.maxReading),
              child: Padding(
                padding: EdgeInsets.all(context.inset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.group,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        EdayaBrandLogo(
                          width: 120,
                          white: context.colors.brightness == Brightness.dark,
                        ),
                        const Preferences(),
                      ],
                    ),
                    const Divider(height: 1),
                    if (c.needsInvitation) ...[
                      Text(
                        t('Invitation requise', 'Invitation required'),
                        style: context.type.headlineLarge,
                      ),
                      Text(
                        t(
                          'Ouvrez le lien d’invitation reçu pour créer un établissement.',
                          'Open the invitation link you received to set up a school.',
                        ),
                      ),
                    ] else ...[
                      Focus(
                        focusNode: c.heading,
                        child: Semantics(
                          header: true,
                          child: Text(
                            t(
                              'Configuration de l’établissement',
                              'School setup',
                            ),
                            style: context.type.headlineLarge,
                          ),
                        ),
                      ),
                      if (!c.locked)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, label) in labels.indexed)
                              Expanded(
                                child: Semantics(
                                  selected: c.step == i + 1,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: Desk.micro,
                                        ),
                                        child: LinearProgressIndicator(
                                          value: i < c.step ? 1 : 0,
                                          minHeight: 3,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: i < c.reached
                                            ? () => c.go(i + 1)
                                            : null,
                                        child: compact
                                            ? Semantics(
                                                label: label,
                                                child: Text('${i + 1}'),
                                              )
                                            : Text(
                                                label,
                                                textAlign: TextAlign.center,
                                                style: c.step == i + 1
                                                    ? context.type.titleSmall
                                                    : null,
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      if (compact && !c.locked)
                        Text(
                          labels[c.step - 1],
                          style: context.type.titleLarge,
                        ),
                      if (c.busy) ...[
                        const LinearProgressIndicator(),
                        Text(
                          c.phase == SetupPhase.sending
                              ? t('Création en cours…', 'Saving your setup…')
                              : t(
                                  'Vérification de l’accès…',
                                  'Checking access…',
                                ),
                        ),
                      ] else if (c.phase == SetupPhase.recover) ...[
                        Text(
                          t(
                            'Établissement créé. Vérifiez à nouveau votre accès.',
                            'Your school was created. Check access again to continue.',
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                            onPressed: c.retryAccess,
                            child: Text(t('Vérifier l’accès', 'Check access')),
                          ),
                        ),
                      ] else ...[
                        if (c.phase == SetupPhase.ready)
                          DeskGroup([
                            Icon(
                              Icons.check_circle,
                              color: context.colors.primary,
                            ),
                            Text(
                              t('Établissement prêt', 'Your school is ready'),
                              style: context.type.titleLarge,
                            ),
                            FilledButton(
                              onPressed: c.openDashboard,
                              child: Text(
                                t(
                                  'Ouvrir le tableau de bord',
                                  'Open dashboard',
                                ),
                              ),
                            ),
                          ]),
                        if (c.phase == SetupPhase.failed)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              t(
                                'Enregistrement non confirmé. Réessayez avec les mêmes informations.',
                                'Save unconfirmed. Retry with the same details.',
                              ),
                              style: TextStyle(color: context.colors.error),
                            ),
                          ),
                        if (c.loading && c.step != 3)
                          const LinearProgressIndicator(),
                        if ((c.step == 2 || c.step == 4) &&
                            !c.locked &&
                            (c.choices.length > 1 ||
                                (c.unavailable && c.choices.isNotEmpty)))
                          DropdownButtonFormField<DatasetChoice>(
                            key: ObjectKey(c.selected),
                            initialValue: c.selected,
                            isExpanded: true,
                            itemHeight: null,
                            decoration: InputDecoration(
                              labelText: t('Programme', 'Curriculum'),
                            ),
                            items: [
                              for (final item in c.choices)
                                DropdownMenuItem(
                                  value: item,
                                  child: Text(
                                    '${item.label} · ${item.version}',
                                  ),
                                ),
                            ],
                            onChanged: c.selectDataset,
                          ),
                        if (c.unavailable && c.step != 3)
                          DeskGroup([
                            Text(
                              t(
                                'Programme indisponible. Vérifiez la version sélectionnée.',
                                'Curriculum unavailable. Check the selected version.',
                              ),
                            ),
                            OutlinedButton(
                              onPressed: c.load,
                              child: Text(t('Réessayer', 'Retry')),
                            ),
                          ]),
                        switch (c.step) {
                          1 => OnboardingSchoolStep(
                            initial: c.draft.school,
                            ownerIdentifier: c.draft.ownerIdentifier,
                            countryCodes: c.codes,
                            onChanged: c.editSchool,
                            onContinue: c.next,
                          ),
                          2 when c.catalog != null => OnboardingStructureStep(
                            key: ObjectKey(c.catalog!),
                            catalog: c.catalog!,
                            templates: c.draft.templates,
                            levels: c.draft.levels,
                            onChanged: c.editStructure,
                            onContinue: c.next,
                            onBack: c.back,
                          ),
                          3 => OnboardingStaffStep(
                            invites: c.draft.invites,
                            ownerIdentifier: c.draft.ownerIdentifier,
                            loginEmail: c.email,
                            onChanged: c.editStaff,
                            onContinue: c.next,
                            onBack: c.back,
                          ),
                          4 => const OnboardingReview(),
                          _ => Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: c.back,
                              child: Text(t('Retour', 'Back')),
                            ),
                          ),
                        },
                        if (c.linked && c.step >= 3 && !c.locked)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: c.finishLinked,
                              child: Text(
                                t(
                                  'Terminer sans appliquer les modifications',
                                  'Finish without applying changes',
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                    const Divider(height: 1),
                    Wrap(
                      spacing: Desk.inset,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (c.email?.isNotEmpty == true)
                          Text(c.email!, style: context.type.bodySmall),
                        TextButton(
                          onPressed: c.busy ? null : c.security,
                          child: Text(
                            t('Sécurité du compte', 'Account security'),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: c.busy ? null : c.signOut,
                          icon: const Icon(Icons.logout, size: Desk.icon),
                          label: Text(t('Se déconnecter', 'Sign out')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
