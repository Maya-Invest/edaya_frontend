import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/permission_names.dart';
import '../../core/scope.dart';

const _parts = ['kind', 'grain', 'gradeLevelId', 'classGroupId', 'subjectId', 'studentId'];
const _grains = ['grade_level', 'class_group', 'subject', 'student'];

String scopeKey(Json scope) => _parts.map((k) => scope[k] ?? '').join('|');
String grainOf(Json scope) => scope['kind'] == 'all' ? scope.s('grain') : scope.s('kind');

/// Which parts of the school a set of rights can be limited to.
typedef Limits = ({List<String> grains, bool classNeeded});

/// The rights a school can give, and the profiles it made from them.
class AccessCatalog {
  AccessCatalog(this.profiles, Json catalog)
    : _policies = {
        for (final row in catalog.list('items')) row.s('permission'): row.obj('scopePolicy'),
      },
      assignable = {
        for (final row in catalog.list('items'))
          if (row.on('staffAssignable')) row.s('permission'),
      };

  final List<Json> profiles;
  final Map<String, Json> _policies;
  final Set<String> assignable;

  Json? profile(String? id) => profiles.where((p) => p.id == id).firstOrNull;

  static Future<AccessCatalog> load(Workspace work) async {
    final (profiles, catalog) = await (
      work.client.staffPermissionProfiles.listAll({'schoolId': work.schoolId}),
      work.client.requestRoute<Json>('GET', '/core/authorization/permission-catalog'),
    ).wait;
    return AccessCatalog(profiles, catalog);
  }

  /// Empty when the rights always cover the whole school.
  List<String> kinds(String permission) {
    final policy = _policies[permission] ?? const {};
    return policy['mode'] == 'resources' ? policy.strings('allowedKinds') : const [];
  }

  Limits limits(Iterable<String> permissions) {
    final some = [
      for (final p in permissions)
        if (kinds(p).isNotEmpty) p,
    ];
    final allowed = {for (final p in some) ...kinds(p)};
    final subject = some.where((p) => kinds(p).contains('subject'));
    return (
      grains: [
        for (final g in _grains)
          if (allowed.contains(g)) g,
      ],
      classNeeded:
          subject.isNotEmpty && subject.every((p) => _policies[p]!.on('subjectClassRequired')),
    );
  }
}

/// Scopes with the words to show for each.
typedef Scopes = Map<String, ({Json scope, String label})>;

List<Json> scopesOf(Object? value) => [
  for (final entry in (value as Scopes? ?? const {}).values) entry.scope,
];

String wholeGrain(String grain, Translate t) => switch (grain) {
  'grade_level' => t('All levels', 'Tous les niveaux'),
  'class_group' => t('All classes', 'Toutes les classes'),
  'subject' => t('All subjects', 'Toutes les matières'),
  'student' => t('All students', 'Tous les élèves'),
  _ => t('Whole school', 'Toute l’école'),
};

/// Names scopes the way the server knows them, a hundred at a time.
Future<Map<String, String>> nameScopes(Workspace work, Iterable<Json> scopes, Translate t) async {
  final names = <String, String>{};
  final asked = <String, Json>{};
  for (final scope in scopes) {
    final key = scopeKey(scope);
    if (scope['kind'] == 'school') {
      names[key] = t('Whole school', 'Toute l’école');
    } else if (scope['kind'] == 'all') {
      names[key] = wholeGrain(scope.s('grain'), t);
    } else {
      asked[key] = {
        for (final part in _parts)
          if (scope[part] != null) part: scope[part],
      };
    }
  }
  final list = asked.values.toList();
  for (var at = 0; at < list.length; at += 100) {
    final answer = await work.client.requestRoute<Json>(
      'POST',
      '/core/authorization/scope-selections/render',
      body: {'academicYearId': work.yearId, 'scopes': list.skip(at).take(100).toList()},
    );
    for (final row in answer.list('scopes')) {
      names[scopeKey(row.obj('scope'))] = row.on('missing')
          ? t('no longer exists', 'n’existe plus')
          : row.s('label');
    }
  }
  return names;
}

/// What a change of rights does to people.
class Impact {
  Impact(this.changes, this.warnings, this.names, this.years);
  final List<Json> changes, warnings;
  final Map<String, String> names, years;

  static Future<Impact> read(Workspace work, Json report, Translate t) async {
    final changes = report.list('changes');
    var names = const <String, String>{};
    try {
      names = await nameScopes(work, [
        for (final row in changes) ...[...row.list('beforeScopes'), ...row.list('afterScopes')],
      ], t);
    } catch (_) {
      // The change is still explained, without its limits.
    }
    return Impact(
      changes,
      [
        for (final row in report.list('warnings'))
          if (row['reason'] != 'shadowed') row,
      ],
      names,
      {for (final y in work.catalog.list('years')) y.id: y.s('name')},
    );
  }

  String where(Json row, String side) =>
      {for (final scope in row.list(side)) names[scopeKey(scope)] ?? '…'}.join(', ');
}

/// Shows what [change] would do and asks before it is done for real.
///
/// [change] is called with `previewOnly` first. Throws [Stopped] when the
/// person decides against it.
Future<void> reviewed(
  BuildContext context, {
  required Future<Json> Function(Json extra) preview,
  required Future<void> Function() apply,
}) async {
  final t = context.lang.t;
  final work = context.work;
  final answer = await preview(const {'previewOnly': true});
  final impact = await Impact.read(work, answer.obj('resolution'), t);
  if (!context.mounted) throw const Stopped();
  final go = await showLevitDialog<bool>(
    context: context,
    builder: (context) => _ImpactDialog(impact),
  );
  if (go != true) throw const Stopped();
  await apply();
}

class _ImpactDialog extends StatelessWidget {
  const _ImpactDialog(this.impact);
  final Impact impact;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final byPerson = <String, List<Json>>{};
    for (final row in impact.changes) {
      final year = impact.years.length > 1 ? impact.years[row['academicYearId']] : null;
      (byPerson[[row.s('staffName'), ?year].join(' · ')] ??= []).add(row);
    }
    Widget line(Json row) {
      final (icon, tone, detail) = switch (row['change']) {
        'added' => (Icons.add, context.ed.ok, impact.where(row, 'afterScopes')),
        'removed' => (Icons.remove, context.ed.danger, impact.where(row, 'beforeScopes')),
        _ => (
          Icons.swap_horiz,
          context.ed.warn,
          '${impact.where(row, 'beforeScopes')} → ${impact.where(row, 'afterScopes')}',
        ),
      };
      final word = switch (row['change']) {
        'added' => t('Added', 'Ajouté'),
        'removed' => t('Removed', 'Retiré'),
        _ => t('Changed', 'Modifié'),
      };
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: tone, semanticLabel: word),
            const SizedBox(width: Gap.sm),
            Expanded(child: TwoLine(permissionName(row.s('permission'), t), detail)),
          ],
        ),
      );
    }

    return AlertDialog(
      title: Text(t('What this changes', 'Ce que cela change')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, minWidth: 360),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (byPerson.isEmpty)
                Text(t('Nobody gains or loses a right.', 'Personne ne gagne ni ne perd de droit.')),
              for (final e in byPerson.entries.take(12)) ...[
                Padding(
                  padding: const EdgeInsets.only(top: Gap.lg, bottom: Gap.xs),
                  child: GroupName(e.key),
                ),
                for (final row in e.value) line(row),
              ],
              if (byPerson.length > 12)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.md),
                  child: Text(
                    t(
                      'and ${byPerson.length - 12} more people',
                      'et ${byPerson.length - 12} autres personnes',
                    ),
                  ),
                ),
              for (final row in impact.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.md),
                  child: Notice(
                    '${row.s('staffName')} · ${permissionName(row.s('permission'), t)} : ${scopeProblem(row.s('reason'), t)}',
                    tone: Tone.warn,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context, false),
          child: Text(t('Go back', 'Revenir')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t('Apply', 'Appliquer')),
        ),
      ],
    );
  }
}

String scopeProblem(String reason, Translate t) => switch (reason) {
  'missing_scope' => t(
    'no class, level or student is chosen, so the right is not given',
    'aucune classe, aucun niveau ni élève choisi : le droit n’est pas accordé',
  ),
  'invalid_scope' => t(
    'a limit does not fit this right and is ignored',
    'une limite ne convient pas à ce droit et est ignorée',
  ),
  _ => reason,
};

/// Lists behind the pickers.
class ScopeLists {
  ScopeLists(this.levels, this.classes, this.subjects);
  final List<Json> levels, classes, subjects;

  static Future<ScopeLists> load(BuildContext context) async {
    final book = context.book;
    final (levels, classes, subjects) = await (book.levels(), book.classes(), book.subjects()).wait;
    return ScopeLists(levels, classes, subjects);
  }
}

/// Where rights apply: levels, classes, subjects or single students.
class ScopeField extends StatefulWidget {
  const ScopeField({
    super.key,
    required this.limits,
    required this.lists,
    required this.value,
    required this.onChanged,
    required this.students,
  });

  final Limits limits;
  final ScopeLists lists;
  final Scopes value;
  final ValueChanged<Scopes> onChanged;
  final Future<List<Pick>> Function(String text) students;

  @override
  State<ScopeField> createState() => _ScopeFieldState();
}

class _ScopeFieldState extends State<ScopeField> with LevitStateMixin {
  late final _level = own(LxVar(''));
  late final _class = own(LxVar(''));
  late final _subject = own(LxVar(''));

  void _put(Json scope, String label) =>
      widget.onChanged({...widget.value, scopeKey(scope): (scope: scope, label: label)});

  void _all(String grain, bool on) => widget.onChanged({
    // "All" and single choices of the same kind cannot be combined.
    for (final e in widget.value.entries)
      if (grainOf(e.value.scope) != grain) e.key: e.value,
    if (on)
      scopeKey({'kind': 'all', 'grain': grain}): (
        scope: {'kind': 'all', 'grain': grain},
        label: wholeGrain(grain, context.lang.t),
      ),
  });

  Widget _picks(String grain, String field, Future<List<Pick>> Function(String) search) =>
      ManyField(
        search: search,
        value: {
          for (final e in widget.value.values)
            if (e.scope['kind'] == grain) e.scope.s(field): e.label,
        },
        onChanged: (picked) => widget.onChanged({
          for (final e in widget.value.entries)
            if (e.value.scope['kind'] != grain) e.key: e.value,
          for (final e in picked.entries)
            scopeKey({'kind': grain, field: e.key}): (
              scope: {'kind': grain, field: e.key},
              label: e.value,
            ),
        }),
      );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (:grains, :classNeeded) = widget.limits;
    final lists = widget.lists;
    List<Pick> named(Iterable<Json> rows) => [for (final r in rows) Pick(r.id, r.s('name'))];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final grain in grains) ...[
          Row(
            children: [
              Expanded(
                child: Text(switch (grain) {
                  'grade_level' => t('Levels', 'Niveaux'),
                  'class_group' => t('Classes', 'Classes'),
                  'subject' => t('Subjects', 'Matières'),
                  _ => t('Students', 'Élèves'),
                }, style: context.type.titleSmall),
              ),
              if (grain != 'subject' || !classNeeded) ...[
                Text(wholeGrain(grain, t), style: context.type.labelSmall),
                Semantics(
                  label: wholeGrain(grain, t),
                  child: Checkbox(
                    value: widget.value.containsKey(scopeKey({'kind': 'all', 'grain': grain})),
                    onChanged: (on) => _all(grain, on ?? false),
                  ),
                ),
              ],
            ],
          ),
          if (!widget.value.containsKey(scopeKey({'kind': 'all', 'grain': grain})))
            switch (grain) {
              'grade_level' => _picks(grain, 'gradeLevelId', searchIn(named(lists.levels))),
              'class_group' => _picks(grain, 'classGroupId', searchIn(named(lists.classes))),
              'student' => _picks(grain, 'studentId', widget.students),
              _ => _subjects(context, classNeeded),
            },
          const SizedBox(height: Gap.md),
        ],
      ],
    );
  }

  Widget _subjects(BuildContext context, bool classNeeded) => LWatch(() {
    final t = context.t;
    final level = _level(), group = _class(), subject = _subject();
    final lists = widget.lists;
    List<Pick> under(List<Json> rows) => [
      for (final r in rows)
        if (r['gradeLevelId'] == level) Pick(r.id, r.s('name')),
    ];
    final classes = under(lists.classes), subjects = under(lists.subjects);
    String? name(List<Pick> from, String id) => from.where((p) => p.id == id).firstOrNull?.label;
    final levels = {for (final l in lists.levels) l.id: l.s('name')};
    final ready = level.isNotEmpty && (!classNeeded || group.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in widget.value.entries)
              if (e.value.scope['kind'] == 'subject')
                InputChip(
                  label: Text(e.value.label),
                  backgroundColor: context.ed.tint,
                  side: BorderSide.none,
                  deleteButtonTooltipMessage: t('Remove', 'Retirer'),
                  onDeleted: () => widget.onChanged({...widget.value}..remove(e.key)),
                ),
          ],
        ),
        const SizedBox(height: Gap.sm),
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceFilter<String>(
              label: t('Level', 'Niveau'),
              value: level.isEmpty ? null : level,
              options: levels,
              onChanged: (value) {
                _level.value = value ?? '';
                _class.value = '';
                _subject.value = '';
              },
            ),
            if (level.isNotEmpty) ...[
              ChoiceFilter<String>(
                label: classNeeded ? t('Class', 'Classe') : t('Any class', 'Toute classe'),
                value: group.isEmpty ? null : group,
                options: {for (final c in classes) c.id: c.label},
                onChanged: (value) => _class.value = value ?? '',
              ),
              ChoiceFilter<String>(
                label: t('Any subject', 'Toute matière'),
                value: subject.isEmpty ? null : subject,
                options: {for (final s in subjects) s.id: s.label},
                onChanged: (value) => _subject.value = value ?? '',
              ),
            ],
            TextButton.icon(
              onPressed: !ready
                  ? null
                  : () => _put(
                      {
                        'kind': 'subject',
                        'gradeLevelId': level,
                        if (group.isNotEmpty) 'classGroupId': group,
                        if (subject.isNotEmpty) 'subjectId': subject,
                      },
                      [
                        name(subjects, subject) ?? t('Any subject', 'Toute matière'),
                        name(classes, group) ?? levels[level] ?? '',
                      ].join(' · '),
                    ),
              icon: const Icon(Icons.add, size: 17),
              label: Text(t('Add', 'Ajouter')),
            ),
          ],
        ),
      ],
    );
  });
}
