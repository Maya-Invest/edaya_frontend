import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/attention.dart';
import '../../app/places.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart' show BenchScope;
import '../shared/terms.dart';
import '../teachers/assignments.dart' show assignsTeachers, postNames;
import 'overview.dart';

/// What needs someone today, how the school stands and which classes to look
/// at first.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/dashboard',
    byPath: false,
    builder: (context, bench) {
      final t = context.t;
      final work = context.work;
      final title = t('Today', 'Aujourd’hui');
      if (work.yearId == null) {
        return Workbench(
          title: title,
          body: EmptyState(
            icon: Icons.date_range_outlined,
            title: t('No school year is open', 'Aucune année scolaire n’est ouverte'),
            detail: t(
              'Choose a year at the top of the page, or create one in Set-up.',
              'Choisissez une année en haut de la page ou créez-en une dans la configuration.',
            ),
            action: Setup.academic.opens(work.can)
                ? OutlinedButton(
                    onPressed: () => context.nav.open(Setup.academic.path),
                    child: Text(t('School years', 'Années scolaires')),
                  )
                : null,
          ),
        );
      }
      final term = termOf(work, bench.filterOrNull('periodId'))?.id;
      final focus = Errand.values.where((f) => f.name == bench.filter('focus')).firstOrNull;
      final book = context.book;
      return Reads<Overview>(
        key: ValueKey(term),
        topics: const [
          'attendance',
          'money',
          'incidents',
          'grades',
          'reports',
          'students',
          'enrollments',
          'classes',
          'calendar',
          'assignments',
          'subjects',
        ],
        load: () =>
            Overview.load(work, term, book.classes, assignsTeachers(work) ? book.unstaffed : null),
        waiting: Workbench(title: title, filters: [TermSwitch(bench)], body: const LoadingState()),
        failed: (context, error, retry) => Workbench(
          title: title,
          filters: [TermSwitch(bench)],
          body: FailedState(message: describeRead(error, t), retry: retry),
        ),
        builder: (context, view) =>
            focus == null ? _Day(bench, view, term) : _Focused(bench, view, term, focus),
      );
    },
  );
}

class _Day extends StatelessWidget {
  const _Day(this.bench, this.view, this.term);
  final Bench bench;
  final Overview view;
  final String? term;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    return Workbench(
      title: t('Today', 'Aujourd’hui'),
      description: [
        lang.longDay(schoolToday(work)),
        t(
          'read at ${lang.time(schoolTime(work, view.data.opt('generatedAt')))}',
          'lu à ${lang.time(schoolTime(work, view.data.opt('generatedAt')))}',
        ),
      ].join(' · '),
      filters: [TermSwitch(bench)],
      actions: [
        IconButton(
          tooltip: t('Refresh', 'Actualiser'),
          onPressed: () => context.session.touch(const ['attendance', 'messages', 'corrections']),
          icon: const Icon(Icons.refresh),
        ),
      ],
      scroll: true,
      body: LayoutBuilder(
        builder: (context, box) {
          final two = box.maxWidth > 900;
          final tasks = _Tasks(bench, view, term);
          final next = _Upcoming(view);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (schoolPeriodsMissing(work)) ...[const NoTerms(), const SizedBox(height: Gap.md)],
              if (two)
                // Side by side, the two cards end together.
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: tasks),
                      const SizedBox(width: Gap.lg),
                      Expanded(flex: 2, child: next),
                    ],
                  ),
                )
              else ...[
                tasks,
                const SizedBox(height: Gap.lg),
                next,
              ],
              _Figures(view),
              if (view.classes.isNotEmpty) ...[
                SectionTitle(t('Classes', 'Classes')),
                _Classes(view, term, shortened: true),
              ],
              const SizedBox(height: Gap.xl),
            ],
          );
        },
      ),
    );
  }
}

bool schoolPeriodsMissing(Workspace work) => termOf(work, null) == null;

/// The classes behind one task, each opening where that task is done.
class _Focused extends StatelessWidget {
  const _Focused(this.bench, this.view, this.term, this.focus);
  final Bench bench;
  final Overview view;
  final String? term;
  final Errand focus;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (title, detail) = switch (focus) {
      Errand.register => (
        t('Classes without a register today', 'Classes sans appel aujourd’hui'),
        t('Open a class to take its attendance.', 'Ouvrez une classe pour faire l’appel.'),
      ),
      Errand.marks => (
        t('Classes with marks missing', 'Classes avec des notes manquantes'),
        t(
          'The least complete come first. Open a class to see its assessments.',
          'Les moins avancées d’abord. Ouvrez une classe pour voir ses évaluations.',
        ),
      ),
      Errand.teachers => (
        t('Classes without all their teachers', 'Classes sans tous leurs enseignants'),
        t(
          'Open a class to name who teaches each subject.',
          'Ouvrez une classe pour nommer l’enseignant de chaque matière.',
        ),
      ),
      Errand.reports => (
        t('Report cards to publish', 'Bulletins à publier'),
        t(
          'Open a class to prepare its report cards.',
          'Ouvrez une classe pour préparer ses bulletins.',
        ),
      ),
    };
    final rows = view.about(focus);
    return Workbench(
      title: title,
      description: detail,
      above: BackLink(t('Today', 'Aujourd’hui'), onTap: () => bench.setFilter({'focus': null})),
      filters: [if (focus != Errand.register && focus != Errand.teachers) TermSwitch(bench)],
      scroll: true,
      body: rows.isEmpty
          ? EmptyState(
              icon: Icons.task_alt,
              title: t('Nothing is left here', 'Il ne reste rien ici'),
            )
          : _Classes(view, term, focus: focus),
    );
  }
}

class _Tasks extends StatelessWidget {
  const _Tasks(this.bench, this.view, this.term);
  final Bench bench;
  final Overview view;
  final String? term;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final attention = context.levit.find<Attention>();
    String some(int n, String oneEn, String manyEn, String oneFr, String manyFr) => n == 1
        ? t('1 $oneEn', '1 $oneFr')
        : t('${lang.number(n)} $manyEn', '${lang.number(n)} $manyFr');
    void to(String path, [Map<String, String> query = const {}]) =>
        context.nav.open(path, {...query, if (path.startsWith('/classes')) 'periodId': ?term});

    return LWatch(() {
      final unread = attention.of(Place.messages);
      final corrections = attention.of(Place.corrections);
      final severe = view.discipline ? view.waiting('high_severity_incidents') : 0;
      final excuses = view.attendance ? view.waiting('pending_justifications') : 0;
      final reports = view.reports ? view.waiting('unpublished_report_cards') : 0;
      final fees = view.money ? view.waiting('overdue_fees') : 0;
      final photos = view.students ? view.waiting('pending_student_photos') : 0;
      final missing = view.unregistered.length;
      final marks = view.incomplete.length;
      final posts = view.posts.values.fold(0, (sum, names) => sum + names.length);
      // The most pressing first: safety, then today, then the term.
      final tasks = [
        if (severe > 0)
          _Task(
            Icons.report_outlined,
            some(
              severe,
              'serious incident open',
              'serious incidents open',
              'incident grave ouvert',
              'incidents graves ouverts',
            ),
            tone: Tone.danger,
            onTap: () => to('/school/events', {'status': 'open'}),
          ),
        if (missing > 0)
          _Task(
            Icons.how_to_reg_outlined,
            some(
              missing,
              'class has no register today',
              'classes have no register today',
              'classe sans appel aujourd’hui',
              'classes sans appel aujourd’hui',
            ),
            tone: Tone.warn,
            onTap: () => bench.setFilter({'focus': Errand.register.name}),
          ),
        if (excuses > 0)
          _Task(
            Icons.event_busy_outlined,
            some(
              excuses,
              'absence reason to answer',
              'absence reasons to answer',
              'motif d’absence à traiter',
              'motifs d’absence à traiter',
            ),
            tone: Tone.warn,
            onTap: () => to('/school/excuses'),
          ),
        if (unread > 0)
          _Task(
            Icons.forum_outlined,
            some(
              unread,
              'conversation waiting for an answer',
              'conversations waiting for an answer',
              'conversation en attente de réponse',
              'conversations en attente de réponse',
            ),
            tone: Tone.warn,
            onTap: () => to('/school/messages'),
          ),
        if (corrections > 0)
          _Task(
            Icons.fact_check_outlined,
            some(
              corrections,
              'correction to decide',
              'corrections to decide',
              'correction à valider',
              'corrections à valider',
            ),
            tone: Tone.warn,
            onTap: () => to('/school/corrections'),
          ),
        if (posts > 0)
          _Task(
            Icons.person_search_outlined,
            some(
              posts,
              'teaching post to fill',
              'teaching posts to fill',
              'poste d’enseignant à pourvoir',
              'postes d’enseignant à pourvoir',
            ),
            tone: Tone.warn,
            onTap: () => bench.setFilter({'focus': Errand.teachers.name}),
          ),
        if (marks > 0)
          _Task(
            Icons.edit_note_outlined,
            some(
              marks,
              'class with marks missing',
              'classes with marks missing',
              'classe avec des notes manquantes',
              'classes avec des notes manquantes',
            ),
            onTap: () => bench.setFilter({'focus': Errand.marks.name}),
          ),
        if (reports > 0)
          _Task(
            Icons.description_outlined,
            some(
              reports,
              'student without a published report card',
              'students without a published report card',
              'élève sans bulletin publié',
              'élèves sans bulletin publié',
            ),
            onTap: () => bench.setFilter({'focus': Errand.reports.name}),
          ),
        if (fees > 0)
          _Task(
            Icons.schedule_outlined,
            some(fees, 'bill overdue', 'bills overdue', 'facture en retard', 'factures en retard'),
            detail: context.money(view.area('finance').i('overdueAmount')),
            onTap: Place.billing.opens(work.can)
                ? () => to('/finance/billing', {'due': 'overdue'})
                : null,
          ),
        if (photos > 0)
          _Task(
            Icons.photo_camera_outlined,
            some(
              photos,
              'photo to check',
              'photos to check',
              'photo à vérifier',
              'photos à vérifier',
            ),
            onTap: () => to('/school/students', {'photos': 'pending'}),
          ),
      ];
      return TitledCard(
        title: t('Needs someone', 'À traiter'),
        rows: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.lg, horizontal: TitledCard.inset),
                child: Row(
                  children: [
                    Icon(Icons.task_alt, color: context.ed.ok),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Text(
                        t(
                          'Nothing is waiting in what you can see.',
                          'Rien n’est en attente parmi ce que vous pouvez voir.',
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...tasks,
          ],
        ),
      );
    });
  }
}

class _Task extends StatelessWidget {
  const _Task(this.icon, this.label, {this.detail, this.tone = Tone.neutral, this.onTap});
  final IconData icon;
  final String label;
  final String? detail;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final (back, front) = switch (tone) {
      Tone.danger => (c.dangerSoft, c.danger),
      Tone.warn => (c.warnSoft, c.warn),
      _ => (c.fill, c.muted),
    };
    return Semantics(
      link: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.control),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: TitledCard.inset),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: back,
                  borderRadius: BorderRadius.circular(Corner.control),
                ),
                child: Icon(icon, size: 19, color: front),
              ),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.type.titleSmall),
                    if (detail != null && largeText(context)) Text(detail!),
                  ],
                ),
              ),
              if (detail != null && !largeText(context))
                Text(detail!, style: context.type.bodyMedium!.copyWith(fontFeatures: tabular)),
              if (onTap != null) ...[
                const SizedBox(width: Gap.sm),
                Icon(Icons.chevron_right, size: 19, color: c.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming(this.view);
  final Overview view;

  static String _kind(String kind, Translate t) => switch (kind) {
    'fee_due' => t('Payment due', 'Échéance de paiement'),
    'report_card_deadline' => t('End of term', 'Fin de période'),
    'exam' => t('Exam', 'Examen'),
    'holiday' => t('No school', 'Pas de cours'),
    _ => t('Calendar', 'Calendrier'),
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final rows = view.upcoming;
    final opens = Place.calendar.opens(work.can);
    var day = '';
    return TitledCard(
      title: t('Next seven days', 'Sept prochains jours'),
      action: t('Calendar', 'Calendrier'),
      onAction: opens ? () => context.nav.open(Place.calendar.path) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              child: Text(t('Nothing planned.', 'Rien de prévu.')),
            ),
          for (final row in rows) ...[
            if (row.day('date') != day)
              Padding(
                padding: const EdgeInsets.only(top: Gap.sm, bottom: 2),
                child: Text(
                  lang.longDay(day = row.day('date')),
                  style: context.type.labelSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.ed.primary,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: Gap.sm),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: row.on('highlight') ? context.ed.warn : context.ed.outline,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: row.s('title')),
                          TextSpan(
                            text: '  ${_kind(row.s('kind'), t)}',
                            style: context.type.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

typedef _Figure = ({String value, String label, String? detail, VoidCallback? open});

/// How the school stands. A figure a person may not read is left out.
class _Figures extends StatelessWidget {
  const _Figures(this.view);
  final Overview view;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final k = view.kpis;
    final academics = view.area('academics');
    final finance = view.area('finance');
    final life = view.area('schoolLife');
    String percent(num? value) => value == null ? '—' : '${lang.number(value)} %';
    VoidCallback? open(Place place, [Map<String, String> query = const {}]) =>
        place.opens(work.can) ? () => context.nav.open(place.path, query) : null;

    final rate = k.n('attendanceRateToday');
    final cards = academics.n('publishedReportCards');
    final figures = <_Figure>[
      if (view.students)
        (
          value: lang.number(k.i('studentCount')),
          label: t('Students', 'Élèves'),
          detail: null,
          open: open(Place.students),
        ),
      if (view.attendance)
        (
          value: percent(rate),
          label: t('Present today', 'Présents aujourd’hui'),
          detail: rate == null
              ? t('No register yet', 'Aucun appel pour le moment')
              : k.i('absencesToday') == 1
              ? t('1 absent', '1 absent')
              : t(
                  '${k.i('absencesToday')} absent',
                  '${k.i('absencesToday')} absent${k.i('absencesToday') < 2 ? '' : 's'}',
                ),
          open: null,
        ),
      if (view.discipline)
        (
          value: lang.number(k.i('openIncidentCount')),
          label: t('Open incidents', 'Incidents ouverts'),
          detail: [
            if (k.i('highSeverityIncidentCount') > 0)
              t(
                '${k.i('highSeverityIncidentCount')} serious',
                '${k.i('highSeverityIncidentCount')} graves',
              ),
            if (life.i('unresolvedDisciplineCount') > 0)
              t(
                '${life.i('unresolvedDisciplineCount')} measures running',
                '${life.i('unresolvedDisciplineCount')} mesures en cours',
              ),
          ].join(' · '),
          open: open(Place.incidents, const {'status': 'open'}),
        ),
      if (view.marks)
        (
          value: percent(academics.n('gradingCompletionPercent')),
          label: t('Marks entered', 'Notes saisies'),
          detail: t('for the term', 'pour la période'),
          open: null,
        ),
      if (view.reports)
        (
          value: cards == null
              ? '—'
              : '${lang.number(cards)} / ${lang.number(academics.i('totalReportCards'))}',
          label: t('Reports published', 'Bulletins publiés'),
          detail: t('for the term', 'pour la période'),
          open: null,
        ),
      if (view.money) ...[
        (
          value: context.money(finance.i('overdueAmount')),
          label: t('Overdue', 'En retard'),
          detail: finance.i('studentsWithBalance') == 1
              ? t('1 student owes', '1 élève a un solde dû')
              : t(
                  '${lang.number(finance.i('studentsWithBalance'))} students owe',
                  '${lang.number(finance.i('studentsWithBalance'))} élèves ont un solde dû',
                ),
          open: open(Place.billing, const {'due': 'overdue'}),
        ),
        (
          value: context.money(finance.i('recentPaymentAmount')),
          label: t('Received in 7 days', 'Reçus en 7 jours'),
          detail: finance.i('recentPaymentCount') == 1
              ? t('1 payment', '1 paiement')
              : t(
                  '${lang.number(finance.i('recentPaymentCount'))} payments',
                  '${lang.number(finance.i('recentPaymentCount'))} paiements',
                ),
          open: open(Place.payments),
        ),
      ],
    ];
    if (figures.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg),
      child: Surface(
        padding: const EdgeInsets.all(Gap.md),
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final fit = (box.maxWidth / (148 * scale)).floor().clamp(1, figures.length);
            // Two even rows read better than one full row and a lone figure.
            final columns = fit >= figures.length ? fit : ((figures.length + 1) ~/ 2).clamp(1, fit);
            return Wrap(
              runSpacing: Gap.sm,
              children: [
                for (final figure in figures)
                  SizedBox(width: box.maxWidth / columns, child: _FigureCell(figure)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FigureCell extends StatelessWidget {
  const _FigureCell(this.figure);
  final _Figure figure;

  @override
  Widget build(BuildContext context) => Semantics(
    link: figure.open != null,
    child: InkWell(
      borderRadius: BorderRadius.circular(Corner.control),
      onTap: figure.open,
      child: Padding(
        padding: const EdgeInsets.all(Gap.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    figure.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodySmall,
                  ),
                ),
                // Blue words are group names, so what opens says it with an arrow.
                if (figure.open != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward, size: 14, color: context.ed.primary),
                ],
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                figure.value,
                style: context.type.headlineSmall!.copyWith(fontFeatures: tabular),
              ),
            ),
            Text(
              figure.detail ?? '',
              style: context.type.labelSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
  );
}

class _Classes extends StatefulWidget {
  const _Classes(this.view, this.term, {this.focus, this.shortened = false});
  final Overview view;
  final String? term;
  final Errand? focus;

  /// Shows first the classes that need someone, and the rest on request.
  final bool shortened;

  @override
  State<_Classes> createState() => _ClassesState();
}

class _ClassesState extends State<_Classes> with LevitStateMixin {
  late final _all = own(false.lx);

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final _Classes(:view, :focus, :term) = widget;
    final rows = view.about(focus);
    final pressing = [
      for (final row in rows)
        if (row['riskLevel'] != 'normal') row,
    ];
    final cut = widget.shortened && !_all() && pressing.length < rows.length;
    final shown = cut ? pressing : rows;
    String percent(num? value) => value == null ? '—' : '${lang.number(value)} %';
    final tabs = [for (final tab in ClassTab.values) (tab.path, tab.permissions)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shown.isNotEmpty)
          RecordList<Json>(
            items: shown,
            idOf: (row) => row.s('classGroupId'),
            labelOf: (row) => [
              row.s('className'),
              if (focus == Errand.teachers)
                postNames(view.posts[row['classGroupId']] ?? const [], lang),
            ].join(', '),
            onOpen: (row) {
              final tab = view.sectionOf(row, tabs, focus);
              if (tab == null) return;
              context.nav.open('/classes/${Uri.encodeComponent(row.s('classGroupId'))}/$tab', {
                'periodId': term,
              });
            },
            columns: [
              Col(
                label: t('Class', 'Classe'),
                flex: 3,
                cell: (_, row) => TwoLine(row.s('className'), row.opt('coordinatorName')),
              ),
              if (focus == Errand.teachers)
                Col(
                  label: t('To fill', 'À pourvoir'),
                  flex: 4,
                  cell: (_, row) => Text(
                    postNames(view.posts[row['classGroupId']] ?? const [], lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyMedium,
                  ),
                )
              else
                Col(
                  label: t('State', 'État'),
                  width: 150,
                  cell: (_, row) => _Risk(row.opt('riskLevel')),
                ),
              if (view.attendance && focus != Errand.teachers)
                Col(
                  label: t('Present today', 'Présents'),
                  width: 120,
                  end: true,
                  from: 620,
                  cell: (_, row) => _Level(
                    percent(row.n('attendanceRateToday')),
                    row.n('attendanceRateToday'),
                    low: 75,
                    fair: 90,
                  ),
                ),
              if (view.marks && focus != Errand.teachers)
                Col(
                  label: t('Marks entered', 'Notes saisies'),
                  width: 120,
                  end: true,
                  from: 520,
                  cell: (_, row) => _Level(
                    percent(row.n('gradingCompletionPercent')),
                    row.n('gradingCompletionPercent'),
                    low: 60,
                    fair: 85,
                  ),
                ),
              if (view.money && focus != Errand.teachers)
                Col(
                  label: t('Overdue bills', 'Factures en retard'),
                  width: 130,
                  end: true,
                  from: 760,
                  cell: (_, row) => Cell(lang.number(row.i('overdueFeeCount'))),
                ),
              if (view.discipline && focus != Errand.teachers)
                Col(
                  label: t('Incidents', 'Incidents'),
                  width: 100,
                  end: true,
                  from: 860,
                  cell: (_, row) => Cell(lang.number(row.i('openIncidentCount'))),
                ),
            ],
          ),
        if (cut)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: TextButton(
                onPressed: () => _all.value = true,
                child: Text(
                  pressing.isEmpty && !view.calm
                      ? t('Show the ${rows.length} classes', 'Afficher les ${rows.length} classes')
                      : pressing.isEmpty
                      ? t(
                          'All ${rows.length} classes are fine. Show them',
                          'Les ${rows.length} classes vont bien. Les afficher',
                        )
                      : t(
                          'Show the ${rows.length - pressing.length} other classes',
                          'Afficher les ${rows.length - pressing.length} autres classes',
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  });
}

class _Risk extends StatelessWidget {
  const _Risk(this.level);
  final String? level;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return switch (level) {
      'needs_action' => StatusPill(t('Needs someone', 'À traiter'), tone: Tone.danger),
      'watch' => StatusPill(t('To watch', 'À surveiller'), tone: Tone.warn),
      _ => StatusPill(t('Fine', 'Rien à signaler'), tone: Tone.ok),
    };
  }
}

/// A rate coloured by the limits the school's overview uses.
class _Level extends StatelessWidget {
  const _Level(this.text, this.value, {required this.low, required this.fair});
  final String text;
  final num? value;
  final int low, fair;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.type.bodyMedium!.copyWith(
      fontFeatures: tabular,
      fontWeight: value != null && value! < fair ? FontWeight.w700 : null,
      color: value == null || value! >= fair
          ? null
          : value! < low
          ? context.ed.danger
          : context.ed.warn,
    ),
  );
}
