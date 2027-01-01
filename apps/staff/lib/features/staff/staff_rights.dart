import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/errors.dart';
import '../../core/permission_names.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import 'access.dart';

const rightsTouches = ['access', 'staff'];

/// Everything one person may do this year, and why.
class Rights {
  Rights(this.catalog, this.defaults, this.bindings, this.effective, this.manual, this.names);
  final AccessCatalog catalog;
  final List<Json> defaults, bindings, effective, manual;
  final Map<String, String> names;

  static Future<Rights> load(BuildContext context, String staff) async {
    final work = context.work;
    final t = context.lang.t;
    final api = work.client;
    final where = {'schoolId': work.schoolId, 'staffId': staff, 'academicYearId': work.yearId};
    final (catalog, defaults, bindings, effective, manual) = await (
      AccessCatalog.load(work),
      api.staffPermissionScopeDefaults.listAll(where),
      api.staffPermissionProfileBindings.listAll(where),
      api.staffPermissionAssignments.listAll({...where, 'status': 'active'}),
      api.staffManualPermissionAssignments.listAll(where),
    ).wait;
    bindings.sort((a, b) => a.i('sortOrder').compareTo(b.i('sortOrder')));
    final chosen = defaults.firstOrNull?.list('scopes') ?? const <Json>[];
    return Rights(
      catalog,
      chosen,
      bindings,
      effective,
      manual,
      await nameScopes(work, [
        ...chosen,
        for (final row in [...bindings, ...manual]) ...row.list('customScopes'),
        for (final row in effective) ...row.list('scopes'),
      ], t),
    );
  }

  Scopes named(Iterable<Json> scopes) => {
    for (final scope in scopes)
      scopeKey(scope): (scope: scope, label: names[scopeKey(scope)] ?? '…'),
  };
  String words(Iterable<Json> scopes) =>
      {for (final scope in scopes) names[scopeKey(scope)] ?? '…'}.join(', ');

  List<Json> given({String? binding, String? assignment, String? permission}) => [
    for (final row in effective)
      if ((binding == null || row['sourceProfileBindingId'] == binding) &&
          (assignment == null || row['sourceManualAssignmentId'] == assignment) &&
          (permission == null || row['permission'] == permission))
        ...row.list('scopes'),
  ];

  /// The earlier profile that already decides this right.
  String? shadow(Json binding, String permission) {
    for (final row in bindings) {
      if (row.id == binding.id) return null;
      final profile = catalog.profile(row.opt('profileId'));
      if (profile != null && profile.strings('permissions').contains(permission)) {
        return profile.s('name');
      }
    }
    return null;
  }
}

class StaffRights extends StatelessWidget {
  const StaffRights(this.bench, this.person, {super.key, required this.assign});
  final Bench bench;
  final Json person;
  final bool assign;

  @override
  Widget build(BuildContext context) => Reads<Rights>(
    key: ValueKey(person.id),
    topics: const ['access'],
    load: () => Rights.load(context, person.id),
    builder: (context, rights) {
      final t = context.t;
      final lang = context.lang;
      final work = context.work;
      Widget right(
        String code,
        List<Json> where, {
        String? shadow,
        List<Json> problems = const [],
      }) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              where.isEmpty ? Icons.remove_circle_outline : Icons.check_circle_outline,
              size: 17,
              color: where.isEmpty ? context.ed.muted : context.ed.ok,
              semanticLabel: where.isEmpty ? t('Not given', 'Non accordé') : t('Given', 'Accordé'),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: TwoLine(
                permissionName(code, t),
                where.isNotEmpty
                    ? rights.words(where)
                    : shadow != null
                    ? t('Decided by “$shadow” above', 'Déjà réglé par « $shadow » plus haut')
                    : problems.isNotEmpty
                    ? scopeProblem(problems.first.s('reason'), t)
                    : t('Not in effect', 'Sans effet'),
              ),
            ),
          ],
        ),
      );
      List<Json> problems(Json row, String code) => [
        for (final w in row.list('warnings'))
          if (w['permission'] == code && w['reason'] != 'shadowed') w,
      ];
      final elevated = rights.effective.isEmpty && rights.bindings.isEmpty && rights.manual.isEmpty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (person['owner'] == true)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'The owner of the school has every right, whatever is set here.',
                  'Le propriétaire de l’école a tous les droits, quoi qu’il soit réglé ici.',
                ),
                tone: Tone.info,
              ),
            )
          else if (elevated)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                t(
                  'No rights this year. This person can sign in but sees nothing of the school.',
                  'Aucun droit cette année. Cette personne peut se connecter mais ne voit rien de l’école.',
                ),
                tone: Tone.warn,
              ),
            ),
          SectionCard(
            t('Where they work', 'Où cette personne travaille'),
            trailing: !assign
                ? null
                : TextButton(
                    onPressed: () => bench.act('defaults'),
                    child: Text(t('Change', 'Modifier')),
                  ),
            children: [
              Text(
                rights.defaults.isEmpty
                    ? t(
                        'Not set. Rights limited to classes or levels need it, or their own choice.',
                        'Non défini. Les droits limités à des classes ou niveaux en ont besoin, ou d’un choix propre.',
                      )
                    : rights.words(rights.defaults),
              ),
            ],
          ),
          SectionCard(
            t('Access profiles', 'Profils d’accès'),
            trailing: !assign
                ? null
                : TextButton.icon(
                    onPressed: () => bench.act('profile'),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(t('Give a profile', 'Donner un profil')),
                  ),
            children: [
              if (rights.bindings.length > 1)
                Text(
                  t(
                    'When two profiles give the same right, the first one decides where it applies.',
                    'Quand deux profils donnent le même droit, le premier décide où il s’applique.',
                  ),
                  style: context.type.bodySmall,
                ),
              if (rights.bindings.isEmpty) Text(t('None', 'Aucun'), style: context.type.bodySmall),
              Ruled(gap: 2, [
                for (final (i, row) in rights.bindings.indexed)
                  _Bound(
                    title:
                        rights.catalog.profile(row.opt('profileId'))?.s('name') ??
                        t('A profile that no longer exists', 'Un profil qui n’existe plus'),
                    detail: rights.words(rights.given(binding: row.id)),
                    warn: row.list('warnings').any((w) => w['reason'] != 'shadowed'),
                    actions: [
                      if (assign) ...[
                        if (i > 0)
                          IconButton(
                            tooltip: t('Move up', 'Monter'),
                            iconSize: 18,
                            onPressed: () => _move(context, rights, i, -1),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                        if (i + 1 < rights.bindings.length)
                          IconButton(
                            tooltip: t('Move down', 'Descendre'),
                            iconSize: 18,
                            onPressed: () => _move(context, rights, i, 1),
                            icon: const Icon(Icons.arrow_downward),
                          ),
                        IconButton(
                          tooltip: t('Change where it applies', 'Modifier où il s’applique'),
                          iconSize: 18,
                          onPressed: () => bench.act('profile', on: row.s('profileId')),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: t('Take the profile away', 'Retirer le profil'),
                          iconSize: 18,
                          onPressed: () => _take(
                            context,
                            'remove-staff-permission-profile',
                            {
                              'staffId': person.id,
                              'academicYearId': work.yearId,
                              'profileId': row['profileId'],
                            },
                            rights.catalog.profile(row.opt('profileId'))?.s('name') ?? '…',
                          ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ],
                    children: [
                      for (final code
                          in rights.catalog.profile(row.opt('profileId'))?.strings('permissions') ??
                              const <String>[])
                        right(
                          code,
                          rights.given(binding: row.id, permission: code),
                          shadow: rights.shadow(row, code),
                          problems: problems(row, code),
                        ),
                    ],
                  ),
              ]),
            ],
          ),
          SectionCard(
            t('Single rights', 'Droits individuels'),
            trailing: !assign
                ? null
                : TextButton.icon(
                    onPressed: () => bench.act('right'),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(t('Give a right', 'Donner un droit')),
                  ),
            children: [
              if (rights.manual.isEmpty) Text(t('None', 'Aucun'), style: context.type.bodySmall),
              Ruled(gap: 2, [
                for (final row in rights.manual)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            right(
                              row.s('permission'),
                              rights.given(assignment: row.id),
                              problems: problems(row, row.s('permission')),
                            ),
                            if (row['status'] != 'active' ||
                                row.opt('startsAt') != null ||
                                row.opt('endsAt') != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 25),
                                child: Text(
                                  [
                                    if (row['status'] == 'inactive') t('Paused', 'Suspendu'),
                                    if (row['status'] == 'expired') t('Expired', 'Expiré'),
                                    if (row.opt('startsAt') case final at?)
                                      t(
                                        'from ${lang.dateTime(schoolTime(work, at))}',
                                        'dès le ${lang.dateTime(schoolTime(work, at))}',
                                      ),
                                    if (row.opt('endsAt') case final at?)
                                      t(
                                        'until ${lang.dateTime(schoolTime(work, at))}',
                                        'jusqu’au ${lang.dateTime(schoolTime(work, at))}',
                                      ),
                                  ].join(' · '),
                                  style: context.type.labelSmall,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (assign) ...[
                        if (rights.catalog.assignable.contains(row['permission']))
                          IconButton(
                            tooltip: t('Edit', 'Modifier'),
                            iconSize: 18,
                            onPressed: () => bench.act('right', on: row.id),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        IconButton(
                          tooltip: t('Take this right away', 'Retirer ce droit'),
                          iconSize: 18,
                          onPressed: () => _take(context, 'remove-staff-permission', {
                            'assignmentId': row.id,
                          }, permissionName(row.s('permission'), t)),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ],
                  ),
              ]),
            ],
          ),
        ],
      );
    },
  );

  Future<void> _move(BuildContext context, Rights rights, int at, int by) async {
    final t = context.t;
    final ids = [for (final row in rights.bindings) row.s('profileId')];
    ids.insert(at + by, ids.removeAt(at));
    await runNow(
      context,
      () => changeRights(context, person.id, 'reorder-staff-permission-profiles', {
        'staffId': person.id,
        'academicYearId': context.work.yearId,
        'profileIds': ids,
      }),
      done: t('Order changed.', 'Ordre modifié.'),
    );
  }

  Future<void> _take(BuildContext context, String command, Json body, String name) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Take “$name” away?', 'Retirer « $name » ?'),
      detail: t(
        '${personName(person)} loses what only this gives, at once.',
        '${personName(person)} perd immédiatement ce que cela seul accordait.',
      ),
      action: t('Take away', 'Retirer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runNow(
      context,
      () => changeRights(context, person.id, command, body),
      done: t('Taken away.', 'Retiré.'),
    );
  }
}

/// Applies a change of rights. Someone who changed their own reopens the
/// school with what they now have.
Future<void> changeRights(BuildContext context, String staff, String command, Json body) async {
  final session = context.session;
  final mine = staff == context.work.member.actor;
  await session.run(command, body, touches: rightsTouches);
  if (mine) await session.restore();
}

class _Bound extends StatelessWidget {
  const _Bound({
    required this.title,
    required this.detail,
    required this.warn,
    required this.actions,
    required this.children,
  });
  final String title, detail;
  final bool warn;
  final List<Widget> actions, children;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.fromLTRB(40, 0, 0, Gap.sm),
      title: TwoLine(title, detail),
      subtitle: !warn
          ? null
          : Text(
              context.t('Some rights are not in effect', 'Certains droits sont sans effet'),
              style: context.type.labelSmall!.copyWith(color: context.ed.warn),
            ),
      controlAffinity: ListTileControlAffinity.leading,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
      children: children,
    ),
  );
}

/// The three ways to change rights share this form: where the person works, a
/// profile, or a single right. Every change is shown before it is made.
class RightsForm extends StatelessWidget {
  const RightsForm(this.bench, this.person, {super.key});
  final Bench bench;
  final Json person;

  @override
  Widget build(BuildContext context) => FormRead<(Rights, ScopeLists)>(
    bench,
    load: () => (Rights.load(context, person.id), ScopeLists.load(context)).wait,
    builder: (context, data) => _form(context, data.$1, data.$2),
  );

  Widget _form(BuildContext context, Rights rights, ScopeLists lists) {
    final t = context.t;
    final work = context.work;
    final catalog = rights.catalog;
    final mode = bench.action;
    final row = switch (mode) {
      'profile' => rights.bindings.where((r) => r['profileId'] == bench.subject).firstOrNull,
      'right' => rights.manual.where((r) => r.id == bench.subject).firstOrNull,
      _ => null,
    };
    Limits limits(FormValues v) => switch (mode) {
      'profile' => catalog.limits(
        catalog.profile(v.opt('what'))?.strings('permissions') ?? const [],
      ),
      'right' => catalog.limits([?v.opt('what')]),
      _ => (grains: const ['grade_level', 'class_group', 'subject', 'student'], classNeeded: false),
    };
    ({String day, String time}) local(String key, String other) {
      final at = row?.at(key);
      if (at == null) return (day: '', time: other);
      final wall = wallClock(work, at);
      return (day: dayKey(wall), time: clockText(wall.hour * 60 + wall.minute));
    }

    // Until someone says where this person works, the form asks where the
    // profile or the right applies. Otherwise it would give almost nothing.
    final placed = row != null || rights.defaults.isNotEmpty;
    final from = local('startsAt', '00:00'), until = local('endsAt', '23:59');
    final where = CustomItem(
      'scopes',
      placed || mode == 'defaults'
          ? t('Classes, levels, subjects or students', 'Classes, niveaux, matières ou élèves')
          : t(
              'Where it applies: classes, levels, subjects or students',
              'Où cela s’applique : classes, niveaux, matières ou élèves',
            ),
      initial: mode == 'defaults'
          ? rights.named(rights.defaults)
          : rights.named(row?.list('customScopes') ?? const []),
      when: (v) =>
          limits(v).grains.isNotEmpty && (mode == 'defaults' || v['useDefaultScopes'] != true),
      builder: (context, value, onChanged, values) => ScopeField(
        limits: limits(values),
        lists: lists,
        value: value as Scopes? ?? const {},
        onChanged: onChanged,
        students: (text) => findStudents(work, text),
      ),
    );
    return FormPanel.on(
      bench,
      key: ValueKey((mode, bench.subject)),
      title: switch (mode) {
        'defaults' => t('Where they work', 'Où cette personne travaille'),
        'profile' =>
          row == null
              ? t('Give an access profile', 'Donner un profil d’accès')
              : t('Where this profile applies', 'Où ce profil s’applique'),
        _ =>
          row == null
              ? t('Give a right', 'Donner un droit')
              : t('Change this right', 'Modifier ce droit'),
      },
      subtitle: Text(personName(person)),
      submit: t('See what changes', 'Voir ce qui change'),
      done: t('Rights updated.', 'Droits mis à jour.'),
      items: [
        if (mode == 'defaults')
          NoteItem(
            t(
              'Rights that can be limited apply here, unless a profile or a right says otherwise.',
              'Les droits qui peuvent être limités s’appliquent ici, sauf si un profil ou un droit précise autre chose.',
            ),
          ),
        if (mode == 'profile' && row == null)
          PickItem.of(
            'what',
            t('Access profile', 'Profil d’accès'),
            options: [
              for (final p in catalog.profiles)
                if (rights.bindings.every((b) => b['profileId'] != p.id))
                  Pick(p.id, p.s('name'), p.opt('description')),
            ],
          ),
        if (mode == 'right' && row == null)
          PickItem.of(
            'what',
            t('Right', 'Droit'),
            options: [
              for (final code in catalog.assignable)
                Pick(code, permissionName(code, t), permissionGroupName(permissionGroup(code), t)),
            ]..sort((a, b) => '${a.detail}${a.label}'.compareTo('${b.detail}${b.label}')),
          ),
        if (row != null)
          CustomItem(
            'what',
            t(
              mode == 'profile' ? 'Access profile' : 'Right',
              mode == 'profile' ? 'Profil d’accès' : 'Droit',
            ),
            initial: mode == 'profile' ? row.s('profileId') : row.s('permission'),
            builder: (context, value, _, _) => Text(
              mode == 'profile'
                  ? catalog.profile('$value')?.s('name') ?? '…'
                  : permissionName('$value', t),
              style: context.type.titleSmall,
            ),
          ),
        if (mode != 'defaults')
          ChoiceItem(
            'useDefaultScopes',
            t('Where it applies', 'Où cela s’applique'),
            initial: row?['useDefaultScopes'] ?? placed,
            options: {
              true: t('Where they work', 'Là où la personne travaille'),
              false: t('Only here', 'Seulement ici'),
            },
            when: (v) => placed && limits(v).grains.isNotEmpty,
          ),
        where,
        if (mode == 'right') ...[
          ChoiceItem(
            'status',
            t('State', 'État'),
            initial: row?.opt('status') ?? 'active',
            options: {
              'active': t('In effect', 'En vigueur'),
              'inactive': t('Paused', 'Suspendu'),
              'expired': t('Expired', 'Expiré'),
            },
          ),
          PairItem(
            DateItem('fromDay', t('From', 'À partir du'), initial: from.day, required: false),
            TimeItem('fromTime', t('At', 'À'), initial: from.time),
          ),
          PairItem(
            DateItem('untilDay', t('Until', 'Jusqu’au'), initial: until.day, required: false),
            TimeItem('untilTime', t('At', 'À'), initial: until.time),
          ),
        ],
      ],
      onSubmit: (values) async {
        String? instant(String day, String time, ({String day, String time}) before, String key) =>
            values.opt(day) == null
            ? null
            : values.s(day) == before.day && values.s(time) == before.time && before.day != ''
            ? row!.s(key)
            : schoolInstant(work, values.s(day), values.s(time)).toIso8601String();
        final limited = limits(values).grains.isNotEmpty;
        final asDefault = values['useDefaultScopes'] == true;
        final (:grains, :classNeeded) = limits(values);
        final scopes = [
          if (limited && (mode == 'defaults' || !asDefault))
            for (final scope in scopesOf(values['scopes']))
              // Choices made for another profile may not fit this one.
              if (grains.contains(grainOf(scope)) &&
                  (!classNeeded || grainOf(scope) != 'subject' || scope['classGroupId'] != null))
                scope,
        ];
        if (limited && scopes.isEmpty && mode != 'defaults' && !asDefault) {
          throw Refusal(t('Choose where it applies.', 'Choisissez où cela s’applique.'));
        }
        final startsAt = instant('fromDay', 'fromTime', from, 'startsAt');
        final endsAt = instant('untilDay', 'untilTime', until, 'endsAt');
        if (startsAt != null &&
            endsAt != null &&
            DateTime.parse(startsAt).isAfter(DateTime.parse(endsAt))) {
          throw Refusal(
            t('The end must come after the start.', 'La fin doit venir après le début.'),
          );
        }
        final who = {'staffId': person.id, 'academicYearId': work.yearId};
        final (command, body) = switch (mode) {
          'defaults' => (
            'configure-staff-permission-scope-defaults',
            <String, dynamic>{...who, 'scopes': scopes},
          ),
          'profile' => (
            'apply-staff-permission-profile',
            <String, dynamic>{
              ...who,
              'profileId': values['what'],
              'customScopes': scopes,
              'useDefaultScopes': limited && asDefault,
            },
          ),
          _ => (
            'assign-staff-permission',
            <String, dynamic>{
              ...who,
              'id': row?.id ?? values.s(PanelForm.identity),
              'schoolId': work.schoolId,
              'permission': values['what'],
              'customScopes': scopes,
              'useDefaultScopes': limited && asDefault,
              'status': values['status'],
              'startsAt': startsAt,
              'endsAt': endsAt,
            },
          ),
        };
        await reviewed(
          context,
          preview: (extra) => work.client.runCommand(command, {...body, ...extra}),
          apply: () => changeRights(context, person.id, command, body),
        );
      },
    );
  }
}
