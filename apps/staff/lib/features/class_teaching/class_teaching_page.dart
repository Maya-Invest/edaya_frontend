import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_teaching_controller.dart';
import 'teaching_subject.dart';
import 'teaching_roster.dart';
import 'teaching_logbook.dart';
import 'teaching_progression.dart';

class ClassTeachingPage extends LScopedView<ClassTeachingController> {
  const ClassTeachingPage(this.classId, {super.key});
  final String classId;
  @override
  List<Object?> get args => [classId];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ClassTeachingController>(
    () => ClassTeachingController(scope.find<AppShellController>(), classId),
  );
  @override
  Widget buildView(BuildContext context, ClassTeachingController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    if (!c.canLoad) {
      return Center(
        child: Text(t('Classe indisponible.', 'Class unavailable.')),
      );
    }
    return SingleChildScrollView(
      key: PageStorageKey(('teaching', classId, c.detailId, c.tab)),
      child: DeskPage(
        title: [
          if (c.selected case final item?)
            catalogLabel(item.title, language)
          else
            t('Progression des matières', 'Subject progress'),
          c.data?.group.name,
        ].whereType<String>().join(' · '),
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.busy || c.modal != null ? null : c.refresh,
          icon: const Icon(Icons.refresh),
        ),
        primary: c.detailId != null
            ? TextButton.icon(
                onPressed: c.busy ? null : () => c.select(null),
                icon: const Icon(Icons.arrow_back),
                label: Text(t('Matières', 'Subjects')),
              )
            : c.exportAllowed
            ? OutlinedButton.icon(
                onPressed: c.busy ? null : () => c.export(language),
                icon: const Icon(Icons.file_download_outlined),
                label: Text(
                  t('Exporter le cahier de textes', 'Export class logbook'),
                ),
              )
            : null,
        body: result(context, c, (data) {
          final items = c.matches(language);
          final item = c.selected;
          if (c.detailId != null && item == null) {
            return Text(t('Matière indisponible.', 'Subject unavailable.'));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (item != null) ...[
                DeskGroup([
                  Text(
                    [
                      item.optional
                          ? t('Optionnelle', 'Optional')
                          : t('Obligatoire', 'Required'),
                      if (item.hours > 0) '${item.hours} h',
                      item.instructors.isEmpty
                          ? t('Non assigné', 'Unassigned')
                          : item.instructors,
                    ].join(' · '),
                  ),
                  if (c.canEditSubject)
                    TextButton.icon(
                      onPressed: c.busy ? null : c.editSubject,
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(t('Modifier la matière', 'Edit subject')),
                    ),
                ]),
                if (c.modal == 'delete')
                  Text(
                    t(
                      'La suppression est gérée depuis le catalogue. Vous pouvez retirer cette matière de la classe.',
                      'Deletion is managed in the catalog. You can withdraw this subject from the class.',
                    ),
                  ),
                if (c.modal == 'edit-subject' && c.canEditSubject)
                  Text(
                    t(
                      'Ouvrez le formulaire de la matière dans le catalogue du niveau.',
                      'Open the subject editor in this grade’s catalog.',
                    ),
                  ),
                if (c.modal != 'subject-roster')
                  _SubjectRow(item, detail: true),
                DeskTabs(
                  values: {
                    'students': t('Élèves', 'Students'),
                    'progression': t('Chapitres', 'Chapters'),
                    'logbook': t('Cahier de textes', 'Logbook'),
                  },
                  selected: c.tab!,
                  onSelected: c.select,
                ),
              ] else
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: Desk.related,
                  spacing: Desk.inset,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: DeskSearchField(
                        field: c.search,
                        label: t(
                          'Matière, catégorie ou enseignant',
                          'Subject, category or teacher',
                        ),
                        onChanged: c.type,
                        submit: c.submit,
                      ),
                    ),
                    Text(
                      t(
                        'Progression globale · ${c.overall}%',
                        'Overall progress · ${c.overall}%',
                      ),
                      style: context.type.titleMedium,
                    ),
                  ],
                ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.notice case final notice?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    switch (notice) {
                      TeachingNotice.stale => t(
                        'La participation a changé. Vérifiez les données actualisées.',
                        'Participation changed. Review the refreshed subjects.',
                      ),
                      TeachingNotice.assessment => t(
                        'Réglez les évaluations à venir avant de retirer cette matière.',
                        'Resolve upcoming assessments before withdrawing this subject.',
                      ),
                      TeachingNotice.protected => t(
                        'Cette matière comporte des séances en cours ou protégées.',
                        'This subject has protected or ongoing lessons.',
                      ),
                      TeachingNotice.failed => t(
                        'Échec de l’opération. Vérifiez vos droits et réessayez.',
                        'Request failed. Check your permissions and try again.',
                      ),
                      TeachingNotice.disabled => t(
                        'Matière retirée de la classe.',
                        'Subject withdrawn from this class.',
                      ),
                      TeachingNotice.enabled => t(
                        'Matière proposée à la classe.',
                        'Subject now offered to this class.',
                      ),
                      TeachingNotice.emptyLogbook => t(
                        'Aucune séance à exporter dans ce cahier de textes.',
                        'This logbook has no lessons to export yet.',
                      ),
                      TeachingNotice.exported => t(
                        'Export du cahier de textes demandé.',
                        'Class logbook export requested.',
                      ),
                    },
                    style: c.problem
                        ? TextStyle(color: context.colors.error)
                        : null,
                  ),
                ),
              if (item != null) ...[
                if (c.tab == 'progression') TeachingProgression(item),
                if (c.tab == 'logbook') TeachingLogbook(item),
                if (c.tab == 'students')
                  TeachingRoster(
                    item,
                    c.uri.queryParameters['rosterAt'],
                    c.modal == 'subject-roster',
                  ),
              ] else if (items.isEmpty)
                Text(
                  t('Aucune matière correspondante.', 'No matching subjects.'),
                )
              else
                DeskPanel(
                  children: [
                    for (final (index, item) in items.indexed) ...[
                      if (index > 0) const Divider(height: 1),
                      _SubjectRow(item),
                    ],
                  ],
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _SubjectRow extends LView<ClassTeachingController> {
  const _SubjectRow(this.item, {this.detail = false});
  final bool detail;
  final TeachingSubject item;
  @override
  Widget buildView(BuildContext context, ClassTeachingController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    final title = catalogLabel(item.title, language);
    final details = [
      if (item.category.isNotEmpty) catalogLabel(item.category, language),
      item.instructors.isEmpty
          ? t('Non assigné', 'Unassigned')
          : item.instructors,
      if (item.hours > 0) '${item.hours} h',
    ].join(' · ');
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: c.busy ? null : () => c.open(item),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
          ),
          child: Text(title, textAlign: TextAlign.start),
        ),
        Text(details, style: context.type.bodyMedium),
      ],
    );
    final pct = '${item.percentage.round()}%';
    final progress = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(width: Desk.micro),
        SizedBox(
          width: 76,
          child: LinearProgressIndicator(
            value: item.percentage / 100,
            semanticsLabel: title,
            semanticsValue: pct,
          ),
        ),
        const SizedBox(width: Desk.related),
        Text(pct),
      ],
    );
    final state = item.offered
        ? t('Proposée', 'Offered')
        : t('Retirée', 'Not offered');
    final status = c.canManage(item)
        ? SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(state),
            value: item.offered,
            onChanged: c.busy
                ? null
                : (_) => c.confirming(item) ? c.cancel() : c.toggle(item),
          )
        : Text(state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 660 &&
                MediaQuery.textScalerOf(context).scale(14) <= 17;
            if (wide) {
              return Row(
                spacing: Desk.section,
                children: [
                  if (!detail) Expanded(child: identity),
                  progress,
                  SizedBox(width: 172, child: status),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.related,
              children: [if (!detail) identity, progress, status],
            );
          },
        ),
        if (c.confirming(item)) ...[
          Text(
            t(
              'Retirer cette matière met fin aux participations et peut annuler des séances futures.',
              'Withdrawing this subject ends participation and may cancel future lessons.',
            ),
          ),
          DeskGroup([
            TextButton(
              onPressed: c.cancel,
              child: Text(t('Annuler', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => c.toggle(item),
              child: Text(t('Retirer de la classe', 'Withdraw from class')),
            ),
          ]),
        ],
      ],
    );
  }
}
