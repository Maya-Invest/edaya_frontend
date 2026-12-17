import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'data/onboarding_service.dart';
import 'onboarding_controller.dart';
import 'school/school_calendar.dart';

class OnboardingReview extends LView<OnboardingController> {
  const OnboardingReview({super.key});

  @override
  Widget buildView(BuildContext context, OnboardingController controller) {
    final c = controller;
    final t = context.t;
    final school = c.draft.school;
    final language = Localizations.localeOf(context).languageCode;
    final grades = c.configured;
    final classes = c.classCount;
    final subjects = c.subjectCount;
    final invites = c.invitations;
    final invalid = c.invalidStep;

    Widget heading(String label, int step) => Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(label, style: context.type.titleMedium),
          ),
        ),
        if (!c.locked)
          TextButton(
            onPressed: () => c.go(step),
            child: Text(
              t('Modifier', 'Edit'),
              semanticsLabel: t('Modifier $label', 'Edit $label'),
            ),
          ),
      ],
    );
    Widget dates(String label, String start, String end) => _pair(
      context,
      label,
      '${SchoolCalendar.displayDate(start, language)} – ${SchoolCalendar.displayDate(end, language)}',
    );
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          heading(_name(school.name, school.shortName), 1),
          Text(
            _line([
              school.city,
              school.country,
              school.timeZone,
              school.financeCurrency,
            ]),
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          dates(
            _line([
              t('Année scolaire', 'Academic year'),
              school.periodType == 'semester'
                  ? t('Semestres', 'Semesters')
                  : t('Trimestres', 'Terms'),
            ]),
            school.academicYearStart,
            school.academicYearEnd,
          ),
          for (final p in school.periods)
            dates(
              SchoolCalendar.displayLabel(p.label, language),
              p.start,
              p.end,
            ),
          const Divider(height: 1),
          heading(t('Classes', 'Classes'), 2),
          if (c.selected case final dataset?
              when c.locked || c.choices.length == 1)
            Text('${dataset.label} · ${dataset.version}'),
          if (grades.isNotEmpty)
            Text(
              _line([
                t(
                  '${grades.length} niveau${grades.length == 1 ? '' : 'x'}',
                  '${grades.length} grade${grades.length == 1 ? '' : 's'}',
                ),
                '$classes ${classes == 1 ? t('classe', 'class') : 'classes'}',
                t(
                  '$subjects matière${subjects == 1 ? '' : 's'}',
                  '$subjects subject${subjects == 1 ? '' : 's'}',
                ),
              ]),
              style: context.type.bodySmall,
            ),
          for (final item in grades)
            _GradeReview(
              item.definition,
              item.row,
              key: ValueKey(item.definition.id),
            ),
          const Divider(height: 1),
          heading(t('Équipe', 'Team'), 3),
          _pair(
            context,
            t('Matricule du propriétaire', 'Owner ID'),
            c.draft.ownerIdentifier?.trim().isNotEmpty == true
                ? c.draft.ownerIdentifier!.trim()
                : t('Non renseigné', 'Not provided'),
          ),
          if (invites.isEmpty)
            Text(t('Aucune invitation', 'No invitations'))
          else ...[
            Text(
              invites.length == 1
                  ? '1 invitation'
                  : '${invites.length} invitations',
              style: context.type.bodySmall,
            ),
            for (final row in invites)
              _pair(
                context,
                row.email.trim(),
                _line([context.roleName(row.role), row.identifier]),
              ),
          ],
          if (!c.locked) ...[
            const Divider(),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: Desk.related,
              runSpacing: Desk.related,
              children: [
                OutlinedButton(
                  onPressed: c.back,
                  child: Text(t('Retour', 'Back')),
                ),
                if (!c.loading && !c.unavailable)
                  FilledButton(
                    onPressed: c.finish,
                    child: Text(
                      invalid != 0
                          ? t('Corriger l’étape $invalid', 'Fix step $invalid')
                          : t('Valider la configuration', 'Confirm setup'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GradeReview extends LView<OnboardingController> {
  const _GradeReview(this.grade, this.row, {super.key});
  final DatasetLevel grade;
  final LevelInput row;

  @override
  Widget buildView(BuildContext context, OnboardingController controller) {
    final t = context.t;
    final id = grade.id;
    final count = row.classCount;
    final names = [
      for (var i = 0; i < count; i++) grade.className(i, row.classNamingMode),
    ];
    final capacity = '${row.capacity} ${t('places', 'seats')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toggle(
          context,
          controller,
          'level/$id',
          grade.name,
          '$count ${count == 1 ? t('classe', 'class') : 'classes'} × $capacity',
        ),
        Padding(
          padding: const EdgeInsets.only(left: Desk.inset),
          child: Text(names.join(' · '), style: context.type.bodyMedium),
        ),
        if (controller.expanded('level/$id'))
          Padding(
            padding: const EdgeInsets.only(left: Desk.inset, top: Desk.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final module in grade.modules.entries) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.related),
                    child: Semantics(
                      header: true,
                      child: Text(
                        module.key.isEmpty
                            ? t('Autres matières', 'Other subjects')
                            : module.key,
                        style: context.type.titleSmall,
                      ),
                    ),
                  ),
                  for (final subject in module.value)
                    _SubjectReview(
                      subject,
                      levelId: id,
                      key: ValueKey(subject.code),
                    ),
                ],
                if (grade.grading case final scale?) ...[
                  const Divider(),
                  _toggle(
                    context,
                    controller,
                    'grading/$id',
                    t('Barème', 'Grading scale'),
                    scale.name,
                  ),
                  if (controller.expanded('grading/$id'))
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Desk.related,
                      children: [
                        Text(
                          t(
                            'Seuil de réussite · ${scale.passThreshold}',
                            'Passing score · ${scale.passThreshold}',
                          ),
                          style: context.type.titleSmall,
                        ),
                        for (final range in scale.ranges)
                          _pair(
                            context,
                            '${range.minScore} ≤ ${t('note', 'score')} ${range.inclusiveMax ? '≤' : '<'} ${range.maxScore}',
                            range.label,
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _SubjectReview extends LView<OnboardingController> {
  const _SubjectReview(this.subject, {required this.levelId, super.key});
  final String levelId;
  final DatasetSubject subject;

  @override
  Widget buildView(BuildContext context, OnboardingController controller) {
    final t = context.t;
    final id = 'subject/$levelId/${subject.code}';
    final n = subject.matters.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toggle(
          context,
          controller,
          id,
          _name(subject.name, subject.shortName),
          _line([
            if (subject.isOptional) t('Option', 'Optional'),
            '$n ${t('chapitre', 'chapter')}${n == 1 ? '' : 's'}',
          ]),
        ),
        if (controller.expanded(id))
          Padding(
            padding: const EdgeInsets.only(
              left: Desk.inset,
              bottom: Desk.inset,
            ),
            child: Column(
              spacing: Desk.related,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _line([
                    if (subject.disciplineName != subject.name)
                      subject.disciplineName,
                    subject.categoryName,
                    '${t('Coefficient', 'Weight')} ${subject.coefficient}',
                    if (!subject.isOptional) t('Obligatoire', 'Required'),
                  ]),
                  style: context.type.bodySmall,
                ),
                for (final (i, chapter) in subject.matters.indexed)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.related,
                    children: [
                      Text('${i + 1}.', style: context.type.bodySmall),
                      Expanded(
                        child: Text(chapter, style: context.type.bodyMedium),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

String _line(List<String?> parts) => parts.nonNulls
    .map((item) => item.trim())
    .where((s) => s.isNotEmpty)
    .toSet()
    .join(' · ');
String _name(String name, String? shortName) => _line([name, shortName]);

Widget _pair(BuildContext context, String label, String value) {
  final title = Text(label, style: context.type.bodyMedium);
  final detail = Text(
    value,
    style: context.type.bodyMedium?.copyWith(
      color: context.colors.onSurfaceVariant,
    ),
  );
  if (MediaQuery.sizeOf(context).width < Desk.phone ||
      MediaQuery.textScalerOf(context).scale(14) > 16) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.micro,
      children: [title, detail],
    );
  }
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Desk.inset,
    children: [
      Expanded(child: title),
      Expanded(child: detail),
    ],
  );
}

Widget _toggle(
  BuildContext context,
  OnboardingController controller,
  String id,
  String title,
  String summary,
) {
  final expanded = controller.expanded(id);
  return Semantics(
    expanded: expanded,
    child: TextButton(
      key: ValueKey(id),
      onPressed: () => controller.toggle(id),
      child: Row(
        spacing: Desk.related,
        children: [
          Expanded(
            child: DeskGroup([
              Text(title),
              Text(summary, style: context.type.bodySmall),
            ]),
          ),
          Icon(
            expanded ? Icons.expand_less : Icons.expand_more,
            size: Desk.icon,
          ),
        ],
      ),
    ),
  );
}
