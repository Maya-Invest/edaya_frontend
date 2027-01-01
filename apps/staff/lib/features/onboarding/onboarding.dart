import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/scope.dart';
import '../entry/entry_frame.dart';
import 'data/onboarding_service.dart';
import 'onboarding_controller.dart';
import 'school/onboarding_school_controller.dart';
import 'school/school_calendar.dart';
import 'staff/onboarding_staff_controller.dart';
import 'structure/onboarding_structure_controller.dart';

/// The first set-up of a school: four short steps, saved as they are typed.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    // The draft is a plain field: a page opened before sign-in was checked only
    // hears about it through the admission.
    context.session.admission.value;
    if (context.session.setup == null) {
      return const EntryFrame(child: SizedBox(height: 160, child: LoadingState()));
    }
    return EntryFrame(
      width: 760,
      full: true,
      child: LScopedView<OnboardingController>.put(
        () => OnboardingController(context.session, context.nav),
        args: [context.session.setup],
        builder: _steps,
      ),
    );
  });

  Widget _steps(BuildContext context, OnboardingController c) {
    final t = context.t;
    if (c.needsInvitation) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('You need an invitation', 'Il vous faut une invitation'),
            style: context.type.headlineMedium,
          ),
          const SizedBox(height: Gap.sm),
          Text(
            t(
              'EDAYA creates schools by invitation. Open the link we sent you, or write to us.',
              'EDAYA crée les écoles sur invitation. Ouvrez le lien reçu ou écrivez-nous.',
            ),
          ),
          const SizedBox(height: Gap.lg),
          Wrap(
            spacing: Gap.sm,
            children: [
              FilledButton(
                onPressed: () => context.nav.open('/support'),
                child: Text(t('Get help', 'Obtenir de l’aide')),
              ),
              TextButton(
                onPressed: context.session.retry,
                child: Text(t('Check my access again', 'Vérifier de nouveau mes accès')),
              ),
              TextButton(onPressed: c.signOut, child: Text(t('Sign out', 'Se déconnecter'))),
            ],
          ),
        ],
      );
    }
    final names = [
      t('School', 'École'),
      t('Classes', 'Classes'),
      t('Team', 'Équipe'),
      t('Check', 'Vérification'),
    ];
    final step = c.step.clamp(1, 4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          focusNode: c.heading,
          child: Semantics(
            header: true,
            child: Text(
              t('Set up your school', 'Configurez votre école'),
              style: context.type.headlineMedium,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t(
            'What you enter is kept on this computer until the school is created.',
            'Votre saisie est conservée sur cet ordinateur jusqu’à la création de l’école.',
          ),
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Gap.lg),
        TabStrip(
          value: '$step',
          tabs: {for (final (i, name) in names.indexed) '${i + 1}': '${i + 1}. $name'},
          closed: {for (var i = c.reached + 1; i <= names.length; i++) '$i'},
          onChanged: (value) => c.go(int.parse(value)),
        ),
        const SizedBox(height: Gap.xl),
        if (c.phase == SetupPhase.editing || c.phase == SetupPhase.failed)
          switch (step) {
            1 => _School(c),
            2 => _Structure(c),
            3 => _Team(c),
            _ => _Review(c),
          }
        else
          _Progress(c),
        const SizedBox(height: Gap.xl),
        Wrap(
          children: [
            TextButton(
              onPressed: c.busy ? null : c.security,
              child: Text(t('Account security', 'Sécurité du compte')),
            ),
            TextButton(
              onPressed: () => context.nav.open('/support'),
              child: Text(t('Get help', 'Obtenir de l’aide')),
            ),
            TextButton(
              onPressed: c.busy ? null : c.signOut,
              child: Text(t('Sign out', 'Se déconnecter')),
            ),
          ],
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.c);
  final OnboardingController c;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    return Surface(
      padding: const EdgeInsets.all(Gap.xxl),
      child: Column(
        children: [
          if (c.busy) ...[const Loader(size: 36), const SizedBox(height: Gap.lg)],
          Semantics(
            liveRegion: true,
            child: Text(
              switch (c.phase) {
                SetupPhase.sending => t('Creating your school…', 'Création de votre école…'),
                SetupPhase.checking => t('Opening your access…', 'Ouverture de vos accès…'),
                SetupPhase.ready => t('Your school is ready', 'Votre école est prête'),
                _ => t(
                  'Your school exists, but did not open yet',
                  'Votre école est créée, mais ne s’est pas encore ouverte',
                ),
              },
              style: context.type.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Gap.lg),
          if (c.phase == SetupPhase.ready)
            FilledButton(
              onPressed: c.openDashboard,
              child: Text(t('Open my school', 'Ouvrir mon école')),
            )
          else if (c.phase == SetupPhase.recover)
            FilledButton(
              onPressed: c.retryAccess,
              child: Text(t('Try to open it again', 'Réessayer de l’ouvrir')),
            ),
        ],
      ),
    );
  });
}

Widget _field(BuildContext context, String label, Widget child, {String? error}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  children: [
    ExcludeSemantics(child: Text(label, style: context.type.labelMedium)),
    const SizedBox(height: 6),
    Semantics(label: label, child: child),
    if (error != null)
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(error, style: context.type.labelSmall!.copyWith(color: context.ed.danger)),
      ),
  ],
);

class _Line extends StatelessWidget {
  const _Line(this.cells);
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.lg),
    child: LayoutBuilder(
      builder: (context, box) => box.maxWidth < cells.length * 180
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Gap.lg, children: cells)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.md,
              children: [for (final cell in cells) Expanded(child: cell)],
            ),
    ),
  );
}

class _School extends StatelessWidget {
  const _School(this.setup);
  final OnboardingController setup;

  @override
  Widget build(BuildContext context) => LScopedView<OnboardingSchoolController>.put(
    () => OnboardingSchoolController(
      context.preferences,
      setup.editSchool,
      setup.next,
      setup.draft.ownerIdentifier,
      setup.draft.school,
    ),
    builder: (context, c) {
      final t = context.t;
      final codes = setup.codes.isEmpty ? const {'CI'} : setup.codes;
      final issues = c.issues(codes);
      String? error(String key) => switch (issues[key]) {
        SchoolIssue.required => t('Required.', 'Champ obligatoire.'),
        SchoolIssue.currency => t('Three letters, such as XOF.', 'Trois lettres, par exemple XOF.'),
        SchoolIssue.date => t('This is not a date.', 'Cette date est incorrecte.'),
        SchoolIssue.reversed => t('Ends before it starts.', 'La fin précède le début.'),
        SchoolIssue.outside => t('Outside the school year.', 'Hors de l’année scolaire.'),
        SchoolIssue.overlap => t('Overlaps another term.', 'Chevauche une autre période.'),
        SchoolIssue.repeated => t('Name already used.', 'Nom déjà utilisé.'),
        SchoolIssue.unsupported => t('Not available yet.', 'Pas encore disponible.'),
        null => null,
      };
      Widget text(String key, String label, {int? max, String? hint}) => _field(
        context,
        label,
        TextField(
          controller: c.field(key),
          focusNode: c.focus(key),
          maxLength: max,
          decoration: InputDecoration(counterText: '', hintText: hint),
          onChanged: (_) => c.edit(key),
        ),
        error: error(key),
      );
      Widget date(String key, String label) =>
          text(key, label, hint: t('YYYY-MM-DD', 'JJ/MM/AAAA'));
      final d = c.draft;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line([text('name', t('School name', 'Nom de l’école'))]),
          _Line([text('short', t('Short name', 'Nom court')), text('city', t('City', 'Ville'))]),
          _Line([
            _field(
              context,
              t('Country', 'Pays'),
              PickField(
                clearable: false,
                value: d.country,
                label: d.country,
                search: searchIn([
                  for (final name in c.countries)
                    Pick(
                      name,
                      name,
                      OnboardingSchoolController.available(name, codes)
                          ? null
                          : t('Not available yet', 'Pas encore disponible'),
                    ),
                ]),
                onChanged: (pick) => c.chooseCountry(pick?.id, codes),
              ),
              error: error('country'),
            ),
            _field(
              context,
              t('Time zone', 'Fuseau horaire'),
              PickField(
                clearable: false,
                value: d.timeZone,
                label: d.timeZone,
                search: searchIn([for (final zone in c.zones) Pick(zone, zone)]),
                onChanged: (pick) => c.chooseZone(pick?.id),
              ),
              error: error('zone'),
            ),
            text('currency', t('Currency', 'Devise'), max: 3, hint: 'XOF'),
          ]),
          SectionTitle(t('School year', 'Année scolaire')),
          _Line([date('start', t('Starts', 'Début')), date('end', t('Ends', 'Fin'))]),
          Align(
            alignment: Alignment.centerLeft,
            child: Segmented<String>(
              label: t('Year divided into', 'Découpage de l’année'),
              value: d.periodType,
              options: {
                'trimester': t('Three terms', 'Trimestres'),
                'semester': t('Two semesters', 'Semestres'),
              },
              onChanged: c.chooseType,
            ),
          ),
          const SizedBox(height: Gap.lg),
          for (var i = 0; i < d.periods.length; i++)
            _Line([
              text('label$i', t('Term', 'Période')),
              date('start$i', t('Starts', 'Début')),
              date('end$i', t('Ends', 'Fin')),
            ]),
          Text(
            t(
              'The first term is active when the school opens.',
              'La première période est active à l’ouverture de l’école.',
            ),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.lg),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => c.submit(codes),
              child: Text(t('Continue to classes', 'Continuer vers les classes')),
            ),
          ),
        ],
      );
    },
  );
}

class _Structure extends StatelessWidget {
  const _Structure(this.setup);
  final OnboardingController setup;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final catalog = setup.catalog;
    if (setup.unavailable) {
      return FailedState(
        message: t(
          'The programme for this country could not be loaded.',
          'Le programme de ce pays n’a pas pu être chargé.',
        ),
        retry: setup.load,
      );
    }
    if (catalog == null) return const SizedBox(height: 160, child: LoadingState());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (setup.choices.length > 1)
          Align(
            alignment: Alignment.centerLeft,
            child: ChoiceFilter<String>(
              label: t('Programme', 'Programme'),
              value: '${setup.selected?.id}@${setup.selected?.version}',
              options: {
                for (final item in setup.choices)
                  '${item.id}@${item.version}': '${item.label} · ${item.version}',
              },
              onChanged: (value) => setup.selectDataset(
                setup.choices.where((d) => '${d.id}@${d.version}' == value).firstOrNull,
              ),
            ),
          ),
        LScopedView<OnboardingStructureController>.put(
          () => OnboardingStructureController(
            catalog,
            setup.draft.templates,
            setup.draft.levels,
            setup.editStructure,
            setup.next,
            setup.back,
          ),
          args: [catalog.id, catalog.version],
          builder: _levels,
        ),
      ],
    );
  });

  Widget _levels(BuildContext context, OnboardingStructureController c) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final template in c.catalog.templates) ...[
          Row(
            children: [
              Checkbox(
                value: c.selected(template),
                semanticLabel: template.label,
                onChanged: template.gradeLevels.isEmpty ? null : (v) => c.toggle(template, v),
              ),
              Expanded(child: TwoLine(template.label, template.description)),
            ],
          ),
          if (c.selected(template))
            for (final grade in template.gradeLevels) _level(context, c, grade),
          const SizedBox(height: Gap.lg),
        ],
        Row(
          children: [
            TextButton(onPressed: c.onBack, child: Text(t('Back', 'Retour'))),
            const Spacer(),
            Text(
              t('${c.classCount} classes', '${c.classCount} classes'),
              style: context.type.bodySmall,
            ),
            const SizedBox(width: Gap.md),
            FilledButton(
              onPressed: c.ready ? c.next : null,
              child: Text(t('Continue to the team', 'Continuer vers l’équipe')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _level(BuildContext context, OnboardingStructureController c, DatasetLevel grade) {
    final t = context.t;
    final row = c.level(grade);
    return Padding(
      key: ValueKey(grade.id),
      padding: const EdgeInsets.fromLTRB(Gap.xxl, 4, 0, 4),
      child: Wrap(
        spacing: Gap.md,
        runSpacing: Gap.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 220,
            child: TwoLine(grade.name, row.classCount == 0 ? null : c.preview(grade)),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: t(
                  'One class fewer in ${grade.name}',
                  'Une classe de moins en ${grade.name}',
                ),
                onPressed: row.classCount == 0 ? null : () => c.adjust(grade, -1),
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 28,
                child: Text(
                  '${row.classCount}',
                  textAlign: TextAlign.center,
                  semanticsLabel: '${grade.name}, ${row.classCount} classes',
                  style: context.type.titleSmall,
                ),
              ),
              IconButton(
                tooltip: t(
                  'One more class in ${grade.name}',
                  'Une classe de plus en ${grade.name}',
                ),
                onPressed: row.classCount >= OnboardingStructureController.maxClasses
                    ? null
                    : () => c.adjust(grade, 1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (row.classCount > 0) ...[
            SizedBox(
              width: 96,
              child: TextFormField(
                initialValue: '${row.capacity}',
                keyboardType: TextInputType.number,
                decoration: InputDecoration(suffixText: t('seats', 'places')),
                onChanged: (value) => c.setCapacity(grade, value),
              ),
            ),
            Segmented<String>(
              label: t('Class names', 'Noms des classes'),
              value: row.classNamingMode,
              options: const {'numerical': '1, 2, 3', 'alphabetical': 'A, B, C'},
              onChanged: (value) => c.setMode(grade, value),
            ),
          ],
        ],
      ),
    );
  }
}

String setupRole(BuildContext context, String role) => switch (role) {
  'deputy_director' => context.t('Deputy principal', 'Directeur adjoint'),
  'studies_director' => context.t('Director of studies', 'Directeur des études'),
  'cpe' => context.t('Head of student life', 'Conseiller d’éducation'),
  'secretary' => context.t('Secretary', 'Secrétaire'),
  'accountant' => context.t('Accountant', 'Comptable'),
  'it_admin' => context.t('IT manager', 'Responsable informatique'),
  _ => role,
};

class _Team extends StatelessWidget {
  const _Team(this.setup);
  final OnboardingController setup;

  @override
  Widget build(BuildContext context) => LScopedView<OnboardingStaffController>.put(
    () => OnboardingStaffController(
      setup.draft.invites,
      setup.draft.ownerIdentifier,
      setup.email,
      setup.editStaff,
      setup.next,
    ),
    builder: (context, c) {
      final t = context.t;
      String? say(StaffIssue? issue) => switch (issue) {
        StaffIssue.email => t('Enter an email address.', 'Saisissez une adresse courriel.'),
        StaffIssue.owner => t('This is your own address.', 'C’est votre propre adresse.'),
        StaffIssue.duplicate => t('Already in the list.', 'Déjà dans la liste.'),
        StaffIssue.identifier => t(
          'Letters, digits and hyphens, 20 at most.',
          'Lettres, chiffres et tirets, 20 au plus.',
        ),
        StaffIssue.duplicateIdentifier => t('ID already used.', 'Matricule déjà utilisé.'),
        StaffIssue.role => t('Choose a role.', 'Choisissez un rôle.'),
        null => null,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t(
              'Invite the people who run the school with you. You can also do this later.',
              'Invitez les personnes qui dirigent l’école avec vous. Vous pourrez aussi le faire plus tard.',
            ),
          ),
          const SizedBox(height: Gap.lg),
          _Line([
            _field(
              context,
              t('Your own staff ID (optional)', 'Votre matricule (facultatif)'),
              TextField(controller: c.owner, focusNode: c.ownerFocus, onChanged: c.editOwner),
              error: say(c.ownerError),
            ),
          ]),
          for (final (i, entry) in c.entries.indexed)
            LScopedView<StaffInviteFields>.put(
              () => StaffInviteFields(entry.input),
              key: ValueKey(entry.id),
              builder: (context, fields) {
                final errors = c.errors(i);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Line([
                        _field(
                          context,
                          t('Email', 'Courriel'),
                          TextField(
                            controller: fields.email,
                            keyboardType: TextInputType.emailAddress,
                            onChanged: (value) => c.edit(entry.id, email: value),
                          ),
                          error: say(errors.email),
                        ),
                        _field(
                          context,
                          t('Role', 'Rôle'),
                          PickField(
                            clearable: false,
                            value: entry.input.role,
                            label: setupRole(context, entry.input.role),
                            search: searchIn([
                              for (final role in invitationRoles)
                                Pick(role, setupRole(context, role)),
                            ]),
                            onChanged: (pick) => c.edit(entry.id, role: pick?.id),
                          ),
                          error: say(errors.role),
                        ),
                        _field(
                          context,
                          t('Staff ID', 'Matricule'),
                          TextField(
                            controller: fields.identifier,
                            onChanged: (value) => c.edit(entry.id, identifier: value),
                          ),
                          error: say(errors.identifier),
                        ),
                      ]),
                    ),
                    IconButton(
                      tooltip: t('Remove this person', 'Retirer cette personne'),
                      onPressed: () => c.remove(entry.id),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                );
              },
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: c.add,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('Add a person', 'Ajouter une personne')),
            ),
          ),
          const SizedBox(height: Gap.xl),
          if (setup.phase == SetupPhase.failed) ...[
            Notice(
              t(
                'The server did not confirm. Send it again.',
                'Le serveur n’a pas confirmé. Renvoyez.',
              ),
              tone: Tone.danger,
              live: true,
            ),
            const SizedBox(height: Gap.md),
          ],
          Row(
            children: [
              TextButton(onPressed: setup.back, child: Text(t('Back', 'Retour'))),
              const Spacer(),
              if (setup.linked)
                FilledButton(
                  onPressed: setup.finishLinked,
                  child: Text(t('Finish set-up', 'Terminer la configuration')),
                )
              else
                FilledButton(
                  onPressed: () => c.submit(skipIncomplete: c.hasIncomplete),
                  child: Text(
                    c.count == 0
                        ? t('Continue without inviting', 'Continuer sans inviter')
                        : t('Check everything', 'Tout vérifier'),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

class _Review extends StatelessWidget {
  const _Review(this.c);
  final OnboardingController c;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final school = c.draft.school;
    final invalid = c.invalidStep;
    String range(String a, String b) => '${context.lang.date(a)} – ${context.lang.date(b)}';
    Widget part(String title, int step, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: context.type.titleMedium)),
                TextButton(
                  onPressed: () => c.go(step),
                  child: Text(
                    t('Change', 'Modifier'),
                    semanticsLabel: t('Change $title', 'Modifier $title'),
                  ),
                ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        part(school.name, 1, [
          Facts([
            (t('Place', 'Lieu'), '${school.city}, ${school.country}'),
            (t('Time zone', 'Fuseau horaire'), school.timeZone),
            (t('Currency', 'Devise'), school.financeCurrency),
            (
              t('School year', 'Année scolaire'),
              range(school.academicYearStart, school.academicYearEnd),
            ),
            for (final p in school.periods)
              (SchoolCalendar.displayLabel(p.label, context.lang.code), range(p.start, p.end)),
          ]),
        ]),
        part(
          t(
            '${c.classCount} classes, ${c.subjectCount} subjects',
            '${c.classCount} classes, ${c.subjectCount} matières',
          ),
          2,
          [
            for (final (:row, :definition) in c.configured)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                title: Text(definition.name, style: context.type.titleSmall),
                subtitle: Text(
                  '${[for (var i = 0; i < row.classCount; i++) definition.className(i, row.classNamingMode)].join(', ')} · ${row.capacity} ${t('seats each', 'places par classe')}',
                  style: context.type.bodySmall,
                ),
                children: [
                  for (final module in definition.modules.entries) ...[
                    if (module.key.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.lg, bottom: Gap.xs),
                        child: GroupName(module.key),
                      ),
                    for (final subject in module.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: TwoLine(
                                subject.name,
                                '${subject.categoryName} · ${subject.matters.length} ${t('chapters', 'chapitres')}${subject.isOptional ? ' · ${t('optional', 'facultative')}' : ''}',
                              ),
                            ),
                            Text(
                              '${t('weight', 'coef.')} ${context.lang.number(subject.coefficient)}',
                              style: context.type.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (definition.grading case final scale?) ...[
                    SectionTitle(scale.name),
                    Facts([
                      (
                        t('Pass mark', 'Seuil de réussite'),
                        context.lang.number(scale.passThreshold),
                      ),
                      for (final r in scale.ranges)
                        (
                          '${context.lang.number(r.minScore)} – ${context.lang.number(r.maxScore)}',
                          r.label,
                        ),
                    ]),
                  ],
                ],
              ),
          ],
        ),
        part(t('Team', 'Équipe'), 3, [
          if (c.draft.ownerIdentifier?.trim().isNotEmpty ?? false)
            Facts([(t('Your staff ID', 'Votre matricule'), c.draft.ownerIdentifier)]),
          if (c.invitations.isEmpty)
            Text(t('Nobody invited yet.', 'Personne d’invité pour l’instant.')),
          for (final person in c.invitations)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: TwoLine(
                person.email.trim(),
                [
                  setupRole(context, person.role),
                  if (person.identifier?.trim().isNotEmpty ?? false) person.identifier!.trim(),
                ].join(' · '),
              ),
            ),
        ]),
        if (c.phase == SetupPhase.failed) ...[
          Notice(
            t(
              'The server did not confirm. Send it again: the school is never created twice.',
              'Le serveur n’a pas confirmé. Renvoyez : l’école n’est jamais créée deux fois.',
            ),
            tone: Tone.danger,
            live: true,
          ),
          const SizedBox(height: Gap.lg),
        ],
        Row(
          children: [
            TextButton(onPressed: c.back, child: Text(t('Back', 'Retour'))),
            const Spacer(),
            FilledButton(
              onPressed: c.loading || c.unavailable
                  ? null
                  : invalid != 0
                  ? () => c.go(invalid)
                  : c.finish,
              child: Text(
                invalid != 0
                    ? t('Complete step $invalid', 'Compléter l’étape $invalid')
                    : t('Create the school', 'Créer l’école'),
              ),
            ),
          ],
        ),
      ],
    );
  });
}
