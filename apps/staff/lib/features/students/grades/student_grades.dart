import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_grades_controller.dart';

String _points(num? score, num outOf) =>
    score == null ? '—' : '${score.toStringAsFixed(1)} / $outOf';

class StudentGrades extends LScopedView<StudentGradesController> {
  const StudentGrades({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<StudentGradesController>(
    () => StudentGradesController(scope.find<StudentProfileController>()),
  );
  @override
  Widget buildView(BuildContext context, StudentGradesController controller) {
    final c = controller, t = context.t;
    return result(
      context,
      c,
      (page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskGroup([
            if (c.manage)
              OutlinedButton.icon(
                icon: const Icon(Icons.grading, size: Desk.icon),
                onPressed: () => c.open(),
                label: Text(t('Évaluations de la classe', 'Class assessments')),
              )
            else
              Text(
                t(
                  'Saisie depuis les évaluations de la classe.',
                  'Marks are entered through class assessments.',
                ),
              ),
            if (c.groups.isNotEmpty) ...[
              Text(
                '${t('Moyenne', 'Average')} · ${_points(page['average'], 20)}',
                style: context.type.titleMedium,
              ),
              Text(
                t(
                  "${page['graded']} notées · ${page['total'] - page['graded']} en attente",
                  "${page['graded']} graded · ${page['total'] - page['graded']} pending",
                ),
              ),
            ],
          ]),
          if (c.groups.isEmpty)
            DeskEmpty(t('Aucune évaluation', 'No assessments')),
          for (final row in c.groups)
            _Subject(row, key: ValueKey(row['subject'])),
        ],
      ),
    );
  }
}

class _Subject extends LView<StudentGradesController> {
  const _Subject(this.row, {super.key});
  final Json row;
  @override
  Widget buildView(BuildContext context, StudentGradesController c) {
    final t = context.t, language = context.labels.language;
    final key = row['subject'] as String;
    final expandable = c.expandable(row), open = c.visible(row);
    final title = Padding(
      padding: const EdgeInsets.symmetric(vertical: Desk.related),
      child: Row(
        children: [
          Expanded(
            child: Text(
              catalogLabel(key, language),
              style: context.type.titleSmall,
            ),
          ),
          if (expandable) ...[
            const SizedBox(width: Desk.inset),
            Text(_points(row['average'], 20)),
            Icon(open ? Icons.expand_less : Icons.expand_more, size: Desk.icon),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        const Divider(height: 1),
        if (expandable)
          InkWell(
            onTap: () => c.toggle(row),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                Text(
                  t(
                    "${row['graded']} sur ${row['total']} notées",
                    "${row['graded']} of ${row['total']} graded",
                  ),
                  style: context.type.bodySmall,
                ),
              ],
            ),
          )
        else
          title,
        if (open)
          for (final item in c.items(key))
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.canOpen(item))
                        TextButton(
                          onPressed: () => c.open(item),
                          child: Text(item['title']),
                        )
                      else
                        Text(item['title']),
                      Text(
                        [
                          SchoolDates.displayDate(
                            item['date'].split('T').first,
                            language,
                          ),
                          ?c.period(item),
                          '× ${item['coefficient']}',
                        ].join(' · '),
                        style: context.type.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Desk.related),
                Text(
                  item['score'] == null
                      ? t('À noter', 'Pending')
                      : _points(item['score'], item['outOf']),
                  style: context.type.titleSmall,
                ),
              ],
            ),
        if (c.more(row))
          TextButton(
            onPressed: c.loadingMore ? null : c.loadMore,
            child: Text(
              c.failed
                  ? t('Réessayer', 'Retry')
                  : t('Notes précédentes', 'Earlier grades'),
            ),
          ),
      ],
    );
  }
}
