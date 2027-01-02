import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/directory.dart';
import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';
import 'organization_picker.dart';

class SchoolsController extends ListingController<School> {
  SchoolsController(super.session, super.nav, this.directory, this.names) : super(path: '/schools');

  final Directory directory;
  final OrganizationNames names;
  bool _labelled = true;

  @override
  String idOf(School item) => item.id;

  @override
  Future<ListPage<School>> load(Map<String, String> query, int offset) async {
    final organization = query['organization'];
    final filter = <String, dynamic>{
      'offset': offset,
      'limit': pageSize,
      if (query['q'] case final q? when q.isNotEmpty) 'search': q,
      if (organization != null) 'organizationId': organization == 'none' ? null : organization,
      if (query['access'] == 'active') 'active': true,
      if (query['access'] == 'suspended') 'active': false,
    };
    List<School> items;
    num total;
    if (_labelled && session.can('ORGANIZATION_READ')) {
      try {
        final result = await session.api.listSchoolsWithOrganizations(filter);
        items = [for (final row in result.items) School(row)];
        total = result.total;
      } on ApiError catch (error) {
        if (error.status != 404) rethrow;
        // Older servers list schools without organization names.
        _labelled = false;
        return load(query, offset);
      }
    } else {
      final result = await session.api.listSchools(filter);
      items = [for (final row in result.items) School(row)];
      total = result.total;
    }
    if (!isClosed) {
      // Names are outputs of this query. Reading the caches while updating
      // them would subscribe the list to its own results and fetch it again.
      Levit.untracked(() {
        directory.rememberSchools(items);
        names.remember([for (final s in items) ?s.organization]);
      });
    }
    return ListPage(
      items,
      offset: offset,
      total: total.toInt(),
      more: offset + items.length < total,
    );
  }

  Future<void> update(
    School school, {
    bool? active,
    Object? organization = _keep,
    required String reason,
  }) => session.change('school.update', {
    'schoolId': school.id,
    'revision': school.revision,
    'active': active ?? school.active,
    'organizationId': identical(organization, _keep) ? school.organizationId : organization,
    'reason': reason,
  }, session.api.updateSchool);

  static const _keep = Object();
}

class SchoolsPage extends StatelessWidget {
  const SchoolsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<SchoolsController>(
    configure: (scope) {
      final names = scope.put(() => OrganizationNames(context.session));
      scope.put(() => SchoolsController(context.session, context.nav, context.directory, names));
    },
    autoWatch: false,
    builder: (context, c) {
      final groups = context.session.can('ORGANIZATION_READ');
      return ListingBench<School>(
        controller: c,
        title: context.t('Schools', 'Écoles'),
        actions: (context, _) => [
          if (context.session.can('INVITATION_MANAGE'))
            FilledButton.icon(
              onPressed: () => context.nav.open('/invitations', {'new': '1'}),
              icon: const Icon(Icons.forward_to_inbox_outlined, size: 18),
              label: Text(context.t('Invite a school', 'Inviter une école')),
            ),
        ],
        filters: (context) => [
          SearchField(
            hint: context.t('School name or city', 'Nom ou ville de l’école'),
            value: c.filter('q'),
            onChanged: (value) => c.setFilter({'q': value}),
          ),
          ChoiceFilter<String>(
            label: context.t('Access', 'Accès'),
            value: oneOfAccess(c.filterOrNull('access')),
            options: {
              'active': context.t('Active', 'Actif'),
              'suspended': context.t('Suspended', 'Suspendu'),
            },
            onChanged: (value) => c.setFilter({'access': value}),
          ),
          if (groups)
            OrganizationFilter(
              names: c.names,
              value: c.filterOrNull('organization'),
              onChanged: (value) => c.setFilter({'organization': value}),
            ),
        ],
        emptyTitle: context.t('No schools yet', 'Aucune école pour le moment'),
        emptyDetail: context.t(
          'Invite someone by email to create the first one.',
          'Invitez une personne par courriel à créer la première.',
        ),
        emptyIcon: Icons.school_outlined,
        leading: (context, school) => Crest(
          seed: school.id,
          name: school.name,
          progress: school.progress,
          suspended: !school.active,
        ),
        labelOf: (school) => [
          school.name,
          school.place,
          school.active ? context.t('active', 'actif') : context.t('suspended', 'suspendu'),
        ].where((v) => v.isNotEmpty).join(', '),
        columns: [
          Col(
            label: context.t('School', 'École'),
            flex: 5,
            cell: (_, school) => TwoLine(school.name, school.place),
          ),
          if (groups)
            Col(
              label: context.t('Organization', 'Organisation'),
              flex: 3,
              from: 700,
              cell: (context, school) => Text(
                school.organization?.name ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyMedium,
              ),
            ),
          Col(
            label: context.t('Setup', 'Configuration'),
            width: 128,
            from: 560,
            cell: (context, school) => Text(
              setupLabel(context, school),
              style: context.type.bodyMedium!.copyWith(
                color: school.ready ? context.ed.muted : context.ed.ink,
              ),
            ),
          ),
          Col(
            label: context.t('Created', 'Création'),
            width: 104,
            from: 820,
            cell: (context, school) => Cell(context.lang.date(school.createdAt)),
          ),
          Col(
            label: context.t('Access', 'Accès'),
            width: 118,
            cell: (context, school) => accessPill(context, school.active),
          ),
        ],
        panel: (context, school, action) {
          if (school == null) return null;
          return switch (action) {
            'access' => _AccessForm(c, school),
            'organization' => _OrganizationForm(c, school),
            _ => _SchoolProfile(c, school),
          };
        },
      );
    },
  );
}

String? oneOfAccess(String? value) => value == 'active' || value == 'suspended' ? value : null;

Widget accessPill(BuildContext context, bool active) => active
    ? StatusPill(context.t('Active', 'Actif'), tone: Tone.ok)
    : StatusPill(context.t('Suspended', 'Suspendu'), tone: Tone.danger, icon: Icons.block);

String setupLabel(BuildContext context, School school) {
  if (school.ready) return context.t('Complete', 'Terminée');
  return context.t('Step ${school.step} of 4', 'Étape ${school.step} sur 4');
}

class _SchoolProfile extends StatelessWidget {
  const _SchoolProfile(this.c, this.school);
  final SchoolsController c;
  final School school;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final manage = session.can('SCHOOL_MANAGE');
    final effective = school.effective;
    final step = school.step.clamp(1, 4) - 1;
    String choice(Object? own, bool value) {
      final state = value ? context.t('On', 'Activé') : context.t('Off', 'Désactivé');
      return own == null
          ? '$state · ${context.t('platform default', 'valeur de la plateforme')}'
          : '$state · ${context.t('school choice', 'choix de l’école')}';
    }

    // What the platform allows, narrowed by what the school switched on.
    final channels =
        (effective['notifications']?['enabled'] as List? ??
                effective['allowedChannels'] as List? ??
                const [])
            .cast<String>();
    return Inspector(
      key: ValueKey(school.id),
      leading: Crest(
        seed: school.id,
        name: school.name,
        progress: school.progress,
        suspended: !school.active,
        size: 48,
      ),
      title: school.name,
      subtitle: Text(
        [school.shortName, school.place].where((v) => v.isNotEmpty).join(' · '),
        style: context.type.bodySmall,
      ),
      status: [
        accessPill(context, school.active),
        if (!school.ready)
          StatusPill(
            '${setupLabel(context, school)} · ${context.copy(setupSteps[step], '')}',
            tone: Tone.info,
            icon: Icons.donut_large,
          ),
      ],
      onClose: c.close,
      actions: [
        if (manage)
          school.active
              ? OutlinedButton.icon(
                  onPressed: () => c.act('access'),
                  icon: const Icon(Icons.block, size: 18),
                  label: Text(context.t('Suspend access', 'Suspendre l’accès')),
                )
              : FilledButton.icon(
                  onPressed: () => c.act('access'),
                  icon: const Icon(Icons.lock_open, size: 18),
                  label: Text(context.t('Restore access', 'Rétablir l’accès')),
                ),
        if (manage && session.can('ORGANIZATION_READ'))
          OutlinedButton(
            onPressed: () => c.act('organization'),
            child: Text(context.t('Change organization', 'Changer d’organisation')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!school.active && school.reason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Notice(
                context.t('Suspended: ${school.reason}', 'Suspendue : ${school.reason}'),
                tone: Tone.danger,
              ),
            ),
          Facts([
            (
              context.t('Organization', 'Organisation'),
              school.organizationId == null
                  ? context.t('None', 'Aucune')
                  : LWatch(
                      () => Text(
                        school.organization?.name ??
                            c.names.of(school.organizationId) ??
                            school.organizationId!,
                        style: context.type.bodyMedium,
                      ),
                    ),
            ),
            (context.t('Created', 'Création'), context.lang.dateTime(school.createdAt)),
            (
              context.t('Setup', 'Configuration'),
              school.ready
                  ? context.t('Complete', 'Terminée')
                  : '${setupLabel(context, school)} · ${context.copy(setupSteps[step], '')}',
            ),
            (
              context.t('Owner account', 'Compte propriétaire'),
              school.ownerId == null
                  ? '—'
                  : LWatch(() {
                      final address = c.directory.ownerAddress(school.ownerId);
                      return address == null
                          ? CopyableId(school.ownerId!)
                          : Text(address, style: context.type.bodyMedium);
                    }),
            ),
            if (school.active)
              (
                context.t('Last access note', 'Dernier motif d’accès'),
                school.reason.isEmpty ? '—' : school.reason,
              ),
            (context.t('School ID', 'Identifiant'), CopyableId(school.id)),
          ]),
          SectionTitle(context.t('Rules in force', 'Règles appliquées')),
          Facts([
            (
              context.t('Channels', 'Canaux'),
              channels.isEmpty ? '—' : channels.map(context.word).join(', '),
            ),
            (
              context.t('Automatic invitations', 'Invitations automatiques'),
              choice(
                school.policy['automaticInvitations'],
                effective['automaticInvitations'] == true,
              ),
            ),
            (
              context.t('Teacher codes', 'Codes enseignant'),
              choice(school.policy['teacherCodes'], effective['teacherCodes'] == true),
            ),
            (
              context.t('Invitation validity', 'Validité des invitations'),
              context.t(
                '${effective['accountInvitationTtlDays']} days',
                '${effective['accountInvitationTtlDays']} jours',
              ),
            ),
            (
              'Spark',
              context.t(
                'Blocked until Spark enforces these rules',
                'Bloqué tant que Spark n’applique pas ces règles',
              ),
            ),
          ]),
          if (session.can('AUDIT_READ')) _RecentActivity(school.id),
          SectionTitle(context.t('Go to', 'Aller à')),
          for (final (allowed, icon, label, path, query) in [
            (
              'SUPPORT_MANAGE',
              Icons.add_comment_outlined,
              context.t('Open a support case', 'Ouvrir un dossier d’assistance'),
              '/support',
              {'new': '1', 'for': school.id},
            ),
            (
              'NOTIFICATION_LOG_READ',
              Icons.send_outlined,
              context.t('Notification deliveries', 'Envois de notifications'),
              '/deliveries',
              {'schoolId': school.id},
            ),
            (
              'OPERATIONS_READ',
              Icons.pending_actions_outlined,
              context.t('Background jobs', 'Tâches en arrière-plan'),
              '/jobs',
              {'schoolId': school.id},
            ),
            (
              'S2S_CLIENT_READ',
              Icons.key_outlined,
              context.t('Integrations', 'Intégrations'),
              '/integrations',
              {'schoolId': school.id},
            ),
            (
              'AUDIT_READ',
              Icons.history,
              context.t('All admin activity', 'Toute l’activité administrative'),
              '/audit',
              {'schoolId': school.id},
            ),
          ])
            if (session.can(allowed))
              PanelLink(icon: icon, label: label, onTap: () => context.nav.open(path, query)),
        ],
      ),
    );
  }
}

class _RecentActivity extends StatefulWidget {
  const _RecentActivity(this.schoolId);
  final String schoolId;

  @override
  State<_RecentActivity> createState() => _RecentActivityState();
}

class _RecentActivityState extends State<_RecentActivity> with LevitStateMixin {
  late final _session = context.session;
  late final _rows = lxAsyncComputed(() async {
    final result = await _session.api.listActivity({
      'schoolId': widget.schoolId,
      'limit': 4,
      'offset': 0,
    });
    return [for (final row in result.items) AuditEntry(row)];
  }, isSensitive: true);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(context.t('Recent admin activity', 'Activité administrative récente')),
      LWatch.status(
        _rows,
        onSuccess: (rows) => rows.isEmpty
            ? Text(
                context.t('No recorded changes.', 'Aucun changement enregistré.'),
                style: context.type.bodySmall,
              )
            : Column(
                children: [
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.action(row.action), style: context.type.labelMedium),
                                OperatorName(row.actorId, style: context.type.bodySmall),
                              ],
                            ),
                          ),
                          const SizedBox(width: Gap.sm),
                          Text(context.lang.ago(row.createdAt), style: context.type.bodySmall),
                        ],
                      ),
                    ),
                ],
              ),
        onWaiting: (_) => const Padding(
          padding: EdgeInsets.all(Gap.md),
          child: Center(child: Loader(size: 20)),
        ),
        onError: (_) => Text(
          context.t('Activity could not be loaded.', 'Activité indisponible.'),
          style: context.type.bodySmall,
        ),
      ),
    ],
  );
}

class _AccessForm extends StatelessWidget {
  const _AccessForm(this.c, this.school);
  final SchoolsController c;
  final School school;

  @override
  Widget build(BuildContext context) {
    final suspend = school.active;
    final done = suspend
        ? context.t('${school.name} is suspended', 'L’accès de ${school.name} est suspendu')
        : context.t('${school.name} is active again', 'L’accès de ${school.name} est rétabli');
    return Inspector(
      title: suspend
          ? context.t('Suspend access', 'Suspendre l’accès')
          : context.t('Restore access', 'Rétablir l’accès'),
      subtitle: Text(school.name, style: context.type.bodySmall),
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) c.endAction();
      },
      scroll: false,
      child: PanelForm(
        danger: suspend,
        submit: suspend
            ? context.t('Suspend access', 'Suspendre l’accès')
            : context.t('Restore access', 'Rétablir l’accès'),
        items: [
          NoteItem(
            suspend
                ? context.t(
                    'Everyone at this school loses access immediately, and its background jobs pause. Temporary support access to its data ends. File links already shared keep working for their short validity.',
                    'Toute l’école perd immédiatement l’accès et ses tâches sont mises en pause. Les accès temporaires d’assistance prennent fin. Les liens de fichiers déjà partagés restent valables pour leur courte durée.',
                  )
                : context.t(
                    'Everyone at this school can sign in again, and its background jobs resume.',
                    'Toute l’école pourra se reconnecter et ses tâches reprendront.',
                  ),
            tone: suspend ? Tone.warn : Tone.info,
          ),
          TextItem.reason(
            context.t('Reason', 'Motif'),
            help: context.t(
              'Recorded in the admin activity.',
              'Consigné dans l’activité administrative.',
            ),
          ),
        ],
        onSubmit: (values) => c.attempt(
          context.t,
          () => c.update(school, active: !suspend, reason: values['reason']! as String),
        ),
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          context.attention.refresh();
          showToast(ScaffoldMessenger.of(context), done);
        },
      ),
    );
  }
}

class _OrganizationForm extends StatelessWidget {
  const _OrganizationForm(this.c, this.school);
  final SchoolsController c;
  final School school;

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Change organization', 'Changer d’organisation'),
    subtitle: Text(school.name, style: context.type.bodySmall),
    onClose: () async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    },
    scroll: false,
    child: PanelForm(
      allowUnchanged: false,
      submit: context.t('Save organization', 'Enregistrer l’organisation'),
      items: [
        CustomItem(
          'organization',
          context.t('Organization', 'Organisation'),
          initial: school.organizationId,
          builder: (_, value, onChanged, _) =>
              OrganizationField(names: c.names, value: value as String?, onChanged: onChanged),
        ),
        TextItem.reason(
          context.t('Reason', 'Motif'),
          help: context.t(
            'Recorded in the admin activity.',
            'Consigné dans l’activité administrative.',
          ),
        ),
      ],
      onSubmit: (values) => c.attempt(
        context.t,
        () => c.update(
          school,
          organization: values['organization'],
          reason: values['reason']! as String,
        ),
      ),
      onCancel: c.endAction,
      onDone: () {
        c.endAction();
        showToast(
          ScaffoldMessenger.of(context),
          context.t('Organization saved', 'Organisation enregistrée'),
        );
      },
    ),
  );
}
