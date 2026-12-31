import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../tools/import_button.dart';
import '../shared/people.dart';
import 'columns.dart';
import 'roster_documents.dart';
import 'student_forms.dart';
import 'student_record.dart';
import 'subject_choices.dart';

/// Everyone enrolled, across the school or in one class.
class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key, this.classId, this.above});

  final String? classId;

  /// The heading of the class this list belongs to.
  final Widget? above;

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> with LevitStateMixin {
  late final _shown = own(LxVar<Set<String>>(savedColumns('students') ?? const {}));

  String get _base => widget.classId == null
      ? '/school/students'
      : '/classes/${Uri.encodeComponent(widget.classId!)}/students';

  Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    final t = context.lang.t;
    final group = widget.classId ?? query['class'];
    final data = await work.client.runGetQuery('/core/directory/students', {
      'q': query.text.isEmpty ? null : query.text,
      'classGroupId': group,
      'periodId': group == null ? null : query['periodId'] ?? schoolPeriod(work, Uri())?['id'],
      'status': query['status'],
      'photoReview': query['photos'],
      'sort': query.sort,
      'sortDir': query.descending ? 'desc' : null,
      'offset': query.offset,
      'limit': pageSize,
    });
    final names = namesOf(work.can('CLASS_READ') ? await _classes() : const []);
    final rows = await withOptionalColumns(
      work,
      [
        for (final row in data.list('rows'))
          {...row, 'className': names[row['classId']], 'yearName': work.year?['name']},
      ],
      _shown.value,
      t,
    );
    final total = data.i('total');
    return ListPage(
      rows,
      offset: query.offset,
      total: total,
      more: rows.isNotEmpty && query.offset + rows.length < total,
    );
  }

  Future<List<Json>> _classes() async {
    try {
      return await context.book.classes();
    } catch (_) {
      return const [];
    }
  }

  void _show(Set<String> columns) {
    _shown.value = columns;
    saveColumns('students', columns);
    context.session.touch(const ['student-columns']);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final inClass = widget.classId != null;
    final mayCreate = work.scopes('STUDENT_CREATE').whereType<SchoolGrantScope>().isNotEmpty;
    final optional = optionalColumns(context);
    return LWatch(() {
      final shown = _shown();
      return ListBench(
        key: ValueKey(_base),
        base: _base,
        title: inClass ? '' : t('Students', 'Élèves'),
        above: widget.above,
        byPath: true,
        wide: true,
        topics: const ['students', 'student-columns', 'classes'],
        load: (query) => _load(context, query),
        search: t('Name or identifier', 'Nom ou matricule'),
        labelOf: personName,
        emptyTitle: inClass
            ? t('No students in this class yet', 'Aucun élève dans cette classe')
            : t('No students yet', 'Aucun élève pour le moment'),
        emptyDetail: mayCreate
            ? t(
                'Add them one by one, or import a whole list from Tools.',
                'Ajoutez-les un par un ou importez une liste depuis Outils.',
              )
            : null,
        emptyIcon: Icons.school_outlined,
        actions: (context, bench, page) => [
          if (inClass && page != null && page.items.isNotEmpty)
            RosterDocuments(classId: widget.classId!, bench: bench),
          if (!inClass) const ImportButton(ImportKind.students),
          if (mayCreate)
            FilledButton.icon(
              onPressed: bench.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('Add a student', 'Ajouter un élève')),
            ),
        ],
        filters: (context, bench) => [
          if (!inClass && work.can('CLASS_READ'))
            Reads<List<Json>>(
              topics: const ['classes'],
              load: context.book.classes,
              waiting: const SizedBox.shrink(),
              failed: (_, _, _) => const SizedBox.shrink(),
              builder: (context, classes) => ChoiceFilter<String>(
                label: t('Class', 'Classe'),
                value: bench.filterOrNull('class'),
                options: {for (final c in classes) c.id: c.s('name')},
                onChanged: (value) => bench.setFilter({'class': value}),
              ),
            ),
          if (inClass && work.periods.length > 1)
            ChoiceFilter<String>(
              label: t('Term', 'Période'),
              value: bench.filterOrNull('periodId') ?? schoolPeriod(work, Uri())?['id'] as String?,
              options: {for (final p in schoolPeriods(work)) p.id: p.s('name')},
              onChanged: (value) {
                rememberSchoolPeriod(work, value);
                bench.setFilter({'periodId': value});
              },
            ),
          ChoiceFilter<String>(
            label: t('Status', 'Statut'),
            value: bench.filterOrNull('status'),
            options: {
              for (final status in const ['active', 'inactive', 'graduated', 'archived'])
                status: PersonStatus.name(status, t),
            },
            onChanged: (value) => bench.setFilter({'status': value}),
          ),
          if (work.can('STUDENT_MANAGE'))
            ChoiceFilter<String>(
              label: t('Photos', 'Photos'),
              value: bench.filterOrNull('photos'),
              options: {'pending': t('To approve', 'À approuver')},
              onChanged: (value) => bench.setFilter({'photos': value}),
            ),
          ColumnPicker(options: optional, shown: shown, onChanged: _show),
        ],
        leading: (context, row) => Portrait(row, student: true, muted: row['status'] != 'active'),
        columns: [
          Col(
            label: t('Student', 'Élève'),
            flex: 3,
            sort: 'name',
            cell: (_, row) => TwoLine(personName(row), row.opt('identifier')),
          ),
          if (!inClass)
            Col(
              label: t('Class', 'Classe'),
              flex: 2,
              sort: 'class',
              cell: (_, row) => Cell(row.opt('className') ?? t('No class', 'Sans classe')),
            ),
          Col(
            label: t('Guardian', 'Responsable'),
            flex: 2,
            from: 980,
            cell: (_, row) => Cell(row.opt('guardianName') ?? '—'),
          ),
          for (final key in shown)
            if (optional[key] case final label?)
              Col(
                label: label,
                flex: 2,
                from: 900,
                cell: (_, row) => Cell(columnText(row, key, lang)),
              ),
          Col(
            label: t('Average', 'Moyenne'),
            width: 88,
            from: 720,
            end: true,
            sort: 'average',
            cell: (_, row) => _Average(studentAverage(row)),
          ),
          Col(
            label: t('Attendance', 'Présence'),
            width: 92,
            from: 800,
            end: true,
            sort: 'attendance',
            cell: (_, row) =>
                Cell(row.n('attendance') == null ? '—' : '${lang.number(row.n('attendance')!)} %'),
          ),
          Col(
            label: t('Status', 'Statut'),
            width: 132,
            from: 640,
            sort: 'status',
            cell: (_, row) => Wrap(
              spacing: 6,
              children: [
                PersonStatus(row.opt('status')),
                if (row.on('pendingPhoto'))
                  Tooltip(
                    message: t('A photo waits for approval', 'Une photo attend une validation'),
                    child: Icon(Icons.add_a_photo_outlined, size: 17, color: context.ed.warn),
                  ),
              ],
            ),
          ),
        ],
        gallery: (context, row, open) => _Card(row, open),
        bulk: !work.can('ENROLLMENT_MANAGE')
            ? null
            : (context, bench, ids) => [
                FilledButton.tonal(
                  onPressed: _sameClass(bench, ids) == null ? null : () => bench.act('subjects'),
                  child: Text(t('Choose optional subjects', 'Choisir les matières facultatives')),
                ),
                if (_sameClass(bench, ids) == null)
                  Text(
                    t(
                      'Select students of one class.',
                      'Sélectionnez des élèves d’une même classe.',
                    ),
                    style: context.type.bodySmall,
                  ),
              ],
        csvName: inClass ? 'class' : 'students',
        csv: [
          (t('Identifier', 'Matricule'), (r) => r['identifier']),
          (t('Last name', 'Nom'), (r) => r['lastName']),
          (t('First name', 'Prénom'), (r) => r['firstName']),
          (t('Class', 'Classe'), (r) => r['className']),
          (t('Guardian', 'Responsable'), (r) => r['guardianName']),
          (t('Average', 'Moyenne'), studentAverage),
          (t('Attendance %', 'Présence %'), (r) => r['attendance']),
          (t('Status', 'Statut'), (r) => PersonStatus.name(r.opt('status'), t)),
          for (final key in shown)
            if (optional[key] case final label?) (label, (r) => columnText(r, key, lang)),
        ],
        panel: (context, bench, id, row) {
          if (id == null) {
            return switch (bench.action) {
              'new' when mayCreate => newStudent(context, bench, classId: widget.classId),
              'subjects' when _sameClass(bench, bench.checked) != null => SubjectChoices(
                students: [
                  for (final row in bench.page().lastValue?.items ?? const <Json>[])
                    if (bench.checked.contains(row.id)) row,
                ],
                classId: _sameClass(bench, bench.checked)!,
                onClose: bench.endAction,
              ),
              _ => null,
            };
          }
          return StudentRecord(key: ValueKey(id), bench: bench, id: id, classId: widget.classId);
        },
      );
    });
  }

  String? _sameClass(Bench bench, Set<String> ids) {
    final work = context.work;
    final rows = [
      for (final row in bench.page().lastValue?.items ?? const <Json>[])
        if (ids.contains(row.id)) row,
    ];
    final classes = {for (final row in rows) row.opt('classId')};
    return rows.isEmpty ||
            rows.length != ids.length ||
            classes.length != 1 ||
            rows.any(
              (r) =>
                  r.opt('enrollmentId') == null ||
                  !work.forStudent('ENROLLMENT_MANAGE', r.id, r.opt('classId')),
            )
        ? null
        : classes.first;
  }
}

/// Marks out of twenty. Color only backs up the number.
class _Average extends StatelessWidget {
  const _Average(this.value);
  final num? value;

  @override
  Widget build(BuildContext context) => Text(
    value == null ? '—' : context.lang.number(value!),
    style: context.type.bodyMedium!.copyWith(
      fontFeatures: tabular,
      fontWeight: value != null && value! < 10 ? FontWeight.w600 : null,
      color: value != null && value! < 10 ? context.ed.danger : null,
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card(this.row, this.open);
  final Json row;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: context.ed.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.surface),
        side: BorderSide(color: context.ed.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            children: [
              Portrait(row, size: 104, student: true, muted: row['status'] != 'active'),
              const SizedBox(height: Gap.md),
              Text(
                personName(row),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.type.titleSmall,
              ),
              Text(
                row.opt('className') ?? row.opt('identifier') ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.labelSmall,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
