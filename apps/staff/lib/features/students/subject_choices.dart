import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';

/// `''` leaves the students as they are, `none`, `annual` or `periods:a,b`.
typedef _Choice = String;

/// Which optional subjects a group of classmates takes, for the year or for
/// some terms. Terms that are over keep what was recorded.
class SubjectChoices extends StatelessWidget {
  const SubjectChoices({
    super.key,
    required this.students,
    required this.classId,
    required this.onClose,
    this.only,
  });

  /// Each row carries its `enrollmentId`.
  final List<Json> students;
  final String classId;

  /// A single subject, when the choice is made from that subject.
  final String? only;
  final VoidCallback onClose;

  Future<List<Json>> _load(Workspace work, String Function(String, String) t) async {
    final pages = <Json>[];
    for (var i = 0; i < students.length; i += 4) {
      pages.addAll(
        await Future.wait([
          for (final student in students.skip(i).take(4))
            work.client.runQuery('get-student-subject-enrollments', {
              'studentId': student.id,
              'academicYearId': work.yearId,
            }),
        ]),
      );
    }
    for (final (i, page) in pages.indexed) {
      final placed = page
          .list('placements')
          .where(
            (p) =>
                p.id == students[i]['enrollmentId'] &&
                p['classGroupId'] == classId &&
                p['status'] != 'closed',
          );
      if (placed.length != 1) {
        throw Refusal(
          t(
            '${personName(students[i])} is no longer in this class. Close and reopen the list.',
            '${personName(students[i])} n’est plus dans cette classe. Fermez puis rouvrez la liste.',
          ),
        );
      }
    }
    return pages;
  }

  static _Choice _held(Json page, Object? enrollment, String subject) {
    final row = page
        .list('enrollments')
        .where(
          (e) =>
              e['studentClassEnrollmentId'] == enrollment &&
              e['classSubjectId'] == subject &&
              e['deletedAt'] == null &&
              e['endedAt'] == null,
        )
        .firstOrNull;
    if (row == null) return 'none';
    if (row['scope'] != 'periods') return 'annual';
    final ids = [for (final p in row.list('periods')) p.s('periodId')]..sort();
    return 'periods:${ids.join(',')}';
  }

  static Set<String> _terms(_Choice choice) => choice.startsWith('periods:')
      ? choice.substring(8).split(',').where((id) => id.isNotEmpty).toSet()
      : const {};

  /// A choice of terms never rewrites the terms that are over.
  static _Choice _keep(_Choice wanted, _Choice held, Set<String> over) {
    if (!wanted.startsWith('periods:')) return wanted;
    final ids = {..._terms(wanted).difference(over), ..._terms(held).intersection(over)}.toList()
      ..sort();
    return ids.isEmpty ? 'none' : 'periods:${ids.join(',')}';
  }

  static Json _selection(_Choice choice) => {
    'scope': choice.startsWith('periods:') ? 'periods' : choice,
    if (choice.startsWith('periods:')) 'periodIds': _terms(choice).toList()..sort(),
  };

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final t = context.t;
    return Reads<List<Json>>(
      key: ValueKey((classId, only, students.map((s) => s.id).join())),
      load: () => _load(work, t),
      waiting: Inspector(title: '', onClose: onClose, child: const LoadingState()),
      failed: (context, error, retry) => Inspector(
        title: t('Optional subjects', 'Matières facultatives'),
        onClose: onClose,
        child: error is Refusal || forbidden(error)
            ? Notice(describeRead(error, t), tone: Tone.warn)
            : FailedState(message: describeRead(error, t), retry: retry),
      ),
      builder: (context, pages) => _form(context, work, pages),
    );
  }

  Widget _form(BuildContext context, Workspace work, List<Json> pages) {
    final t = context.t;
    final today = schoolToday(work);
    final periods = pages.first.list('periods')
      ..sort((a, b) => a.s('startDate').compareTo(b.s('startDate')));
    final over = {
      for (final p in periods)
        if (p.day('endDate').compareTo(today) < 0) p.id,
    };
    // A subject whose settings differ between two reads was just changed.
    final offerings = [
      for (final o in pages.first.list('offerings'))
        if (o['classGroupId'] == classId &&
            (only == null || o.id == only) &&
            o.on('isOptional') &&
            o['isOffered'] != false)
          o,
    ];
    _Choice common(String subject) {
      final held = {
        for (final (i, page) in pages.indexed) _held(page, students[i]['enrollmentId'], subject),
      };
      return held.length == 1 ? held.first : '';
    }

    final who = students.length == 1
        ? personName(students.first)
        : t('${students.length} students', '${students.length} élèves');
    if (offerings.isEmpty) {
      return Inspector(
        title: t('Optional subjects', 'Matières facultatives'),
        subtitle: Text(who),
        onClose: onClose,
        child: Notice(
          t(
            'This class offers no optional subject. Mark a subject as optional in Set-up → Subjects.',
            'Cette classe ne propose aucune matière facultative. Rendez une matière facultative dans Configuration → Matières.',
          ),
        ),
      );
    }
    return FormPanel(
      title: t('Optional subjects', 'Matières facultatives'),
      subtitle: Text(who),
      submit: t('Save choices', 'Enregistrer les choix'),
      done: t('Choices saved.', 'Choix enregistrés.'),
      allowUnchanged: false,
      onClose: onClose,
      items: [
        if (over.isNotEmpty)
          NoteItem(
            t(
              'Terms that are over keep what was recorded.',
              'Les périodes terminées gardent ce qui est enregistré.',
            ),
          ),
        for (final o in offerings)
          CustomItem(
            o.id,
            catalogLabel(o.s('name'), context.lang.code),
            initial: common(o.id),
            builder: (context, value, onChanged, _) => _Field(
              value: value as String? ?? '',
              mixed: common(o.id).isEmpty,
              periods: periods,
              over: over,
              onChanged: onChanged,
            ),
          ),
      ],
      onSubmit: (values) async {
        final operations = <Json>[];
        final revisions = <String, Object?>{};
        for (final o in offerings) {
          final wanted = values.s(o.id);
          if (wanted.isEmpty) continue;
          for (final (i, page) in pages.indexed) {
            final held = _held(page, students[i]['enrollmentId'], o.id);
            final next = _keep(wanted, held, over);
            if (next == held) continue;
            revisions[o.id] = o['participationRevision'];
            operations.add({
              'studentClassEnrollmentId': students[i]['enrollmentId'],
              'classSubjectId': o.id,
              'selection': _selection(next),
            });
          }
        }
        if (operations.isEmpty) {
          throw Refusal(t('Nothing to change.', 'Rien à modifier.'));
        }
        if (operations.length > 500) {
          throw Refusal(
            t(
              'This is too much at once. Select fewer students.',
              'C’est trop en une fois. Sélectionnez moins d’élèves.',
            ),
          );
        }
        try {
          await context.session.run(
            'manage-student-subject-enrollments',
            {'operations': operations, 'expectedRevisions': revisions},
            touches: const ['student-subjects', 'enrollments'],
          );
        } catch (error) {
          if (errorCode(error) != 'SUBJECT_PARTICIPATION_REVISION_CONFLICT') rethrow;
          throw Refusal(
            t(
              'Someone changed these choices meanwhile. Close and reopen to see them.',
              'Quelqu’un a modifié ces choix entre-temps. Fermez puis rouvrez pour les voir.',
            ),
          );
        }
      },
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.value,
    required this.mixed,
    required this.periods,
    required this.over,
    required this.onChanged,
  });
  final _Choice value;
  final bool mixed;
  final List<Json> periods;
  final Set<String> over;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final terms = SubjectChoices._terms(value);
    final scope = value.startsWith('periods:') ? 'periods' : value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Segmented<String>(
            value: scope,
            options: {
              if (mixed) '': t('Leave as is', 'Ne pas changer'),
              'none': t('Not taken', 'Non suivie'),
              'annual': t('All year', 'Toute l’année'),
              if (periods.length > 1) 'periods': t('Some terms', 'Certaines périodes'),
            },
            onChanged: (next) => onChanged(
              next == 'periods'
                  ? 'periods:${periods.where((p) => !over.contains(p.id)).map((p) => p.id).join(',')}'
                  : next,
            ),
          ),
        ),
        if (scope == 'periods')
          Wrap(
            spacing: Gap.sm,
            children: [
              for (final p in periods)
                FilterChip(
                  label: Text(p.s('name')),
                  selected: terms.contains(p.id),
                  onSelected: over.contains(p.id)
                      ? null
                      : (on) {
                          final next = {...terms};
                          on ? next.add(p.id) : next.remove(p.id);
                          onChanged(
                            next.isEmpty ? 'none' : 'periods:${(next.toList()..sort()).join(',')}',
                          );
                        },
                ),
            ],
          ),
      ],
    );
  }
}
