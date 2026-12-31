import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/csv.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import 'school_events.dart';

const _topics = ['calendar'];
const _base = '/school/calendar';

(Color, Color) _paint(BuildContext context, EventKind kind) => switch (kind) {
  EventKind.holiday => (context.ed.warnSoft, context.ed.warn),
  EventKind.vacation => (context.ed.infoSoft, context.ed.info),
  EventKind.ceremony => (context.ed.tint, context.ed.onTint),
  EventKind.closure => (context.ed.dangerSoft, context.ed.danger),
};

/// The school year: a month at a time, or everything as one list.
class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) => BenchScope(
    base: _base,
    byPath: false,
    builder: (context, bench) {
      final t = context.t;
      final work = context.work;
      final title = t('Calendar', 'Calendrier');
      if (work.yearId == null) {
        return Workbench(
          title: title,
          body: EmptyState(
            icon: Icons.calendar_month_outlined,
            title: t('Choose a school year first', 'Choisissez d’abord une année scolaire'),
          ),
        );
      }
      return Reads<(List<SchoolEvents>, Map<String, String>)>(
        topics: _topics,
        load: () async {
          final events = work.client.calendarEvents.listAll({
            'schoolId': work.schoolId,
            'academicYearId': work.yearId,
          });
          // The names of classes help, but the calendar opens without them.
          final book = context.book;
          final names = Future.wait([book.classes(), book.levels()]).then(
            (all) => {...namesOf(all[0]), ...namesOf(all[1])},
            onError: (_) => <String, String>{},
          );
          return (SchoolEvents.group(await events), await names);
        },
        waiting: Workbench(title: title, body: const LoadingState()),
        builder: (context, data) => _Year(bench, title, data.$1, data.$2),
      );
    },
  );
}

class _Year extends StatelessWidget {
  const _Year(this.bench, this.title, this.events, this.names);
  final Bench bench;
  final String title;
  final List<SchoolEvents> events;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = work.can('SCHOOL_CONFIGURE');
    final text = bench.filter('q');
    final kind = EventKind.values.where((k) => k.name == bench.filterOrNull('type')).firstOrNull;
    final shown = [
      for (final e in events)
        if ((kind == null || e.kind == kind) &&
            matches(text, [e.title, e.first['description'], e.first['location']]))
          e,
    ];
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final list = narrow || text.isNotEmpty || bench.filter('view') == 'list';
    final start = work.year!.s('startDate').split('T').first;
    final end = work.year!.s('endDate').split('T').first;
    final today = schoolToday(work);
    final asked = bench.filterOrNull('month');
    final month = RegExp(r'^\d{4}-\d{2}$').hasMatch(asked ?? '')
        ? asked!
        : (today.compareTo(start) < 0
                  ? start
                  : today.compareTo(end) > 0
                  ? end
                  : today)
              .substring(0, 7);
    final id = bench.selectedId;
    final open = events.where((e) => e.records.any((r) => r.id == id)).firstOrNull;
    return Workbench(
      title: title,
      count: context.lang.number(events.length),
      onClosePanel: bench.action == null ? bench.close : null,
      actions: [
        if (!narrow)
          Segmented<bool>(
            label: t('View', 'Affichage'),
            value: list,
            options: {false: t('Month', 'Mois'), true: t('Year', 'Année')},
            onChanged: (value) =>
                bench.setFilter({'view': value ? 'list' : null, if (!value) 'q': null}),
          ),
        IconButton(
          tooltip: t('Export as CSV', 'Exporter en CSV'),
          onPressed: shown.isEmpty ? null : () => _export(context, shown),
          icon: const Icon(Icons.download),
        ),
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New event', 'Nouvel événement')),
          ),
      ],
      filters: [
        SearchField(
          value: text,
          hint: t('Title, place or notes', 'Titre, lieu ou notes'),
          onChanged: (value) => bench.setFilter({'q': value.isEmpty ? null : value}),
        ),
        ChoiceFilter<String>(
          label: t('Kind', 'Type'),
          value: kind?.name,
          options: {for (final k in EventKind.values) k.name: t(k.label.$1, k.label.$2)},
          onChanged: (value) => bench.setFilter({'type': value}),
        ),
      ],
      panel: _panel(context, manages, open),
      body: list
          ? _agenda(context, shown, today)
          : _MonthGrid(
              bench: bench,
              month: month,
              events: shown,
              today: today,
              range: (start, end),
              onDay: manages ? (day) => bench.create(on: day) : null,
            ),
    );
  }

  Widget? _panel(BuildContext context, bool manages, SchoolEvents? open) {
    if (bench.action == 'new') return manages ? _EventForm(bench, null, bench.subject) : null;
    if (bench.selectedId == null) return null;
    if (open == null) {
      final t = context.t;
      return Inspector(
        title: t('Event', 'Événement'),
        onClose: bench.close,
        child: Notice(
          t(
            'This event is no longer in the calendar.',
            'Cet événement n’est plus dans le calendrier.',
          ),
          tone: Tone.warn,
        ),
      );
    }
    return bench.action == 'edit' && manages
        ? _EventForm(bench, open, null, key: ValueKey(open.id))
        : _event(context, open, manages);
  }

  String _for(BuildContext context, SchoolEvents e) => e.wholeSchool
      ? context.t('Whole school', 'Toute l’école')
      : e.scopes.map((id) => names[id] ?? context.t('Another class', 'Autre classe')).join(', ');

  String _span(BuildContext context, SchoolEvents e) => [
    if (e.from == e.to)
      context.lang.longDay(e.from)
    else
      '${context.lang.day(e.from)} – ${context.lang.day(e.to)}',
    if (e.hours.isNotEmpty) e.hours,
  ].join(' · ');

  Widget _event(BuildContext context, SchoolEvents e, bool manages) {
    final t = context.t;
    final (soft, ink) = _paint(context, e.kind);
    return Inspector(
      title: e.title,
      subtitle: Text(_span(context, e)),
      onClose: bench.close,
      leading: CircleAvatar(
        backgroundColor: soft,
        child: Icon(Icons.event_outlined, color: ink, size: 20),
      ),
      status: [
        StatusPill(t(e.kind.label.$1, e.kind.label.$2)),
        if (e.closed) StatusPill(t('No classes', 'Pas de cours'), tone: Tone.warn),
      ],
      actions: [
        if (manages) ...[
          FilledButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
          TextButton(onPressed: () => _remove(context, e), child: Text(t('Delete', 'Supprimer'))),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts([
            (t('For', 'Pour'), _for(context, e)),
            if (e.first.opt('location') case final place?) (t('Place', 'Lieu'), place),
          ]),
          if (e.first.opt('description') case final text?) ...[
            const SizedBox(height: Gap.md),
            SelectableText(text),
          ],
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context, SchoolEvents e) async {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final sure = await confirm(
      context,
      title: t('Delete “${e.title}”?', 'Supprimer « ${e.title} » ?'),
      detail: e.records.length == 1
          ? t(
              'It disappears from the calendar of families and teachers.',
              'Il disparaît du calendrier des familles et des enseignants.',
            )
          : t(
              'It is removed for all ${e.records.length} classes.',
              'Il est supprimé pour les ${e.records.length} classes.',
            ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final ids = [for (final row in e.records) row.id];
    final gone = await runNow(context, () async {
      ids.length == 1
          ? await work.client.calendarEvents.delete(id: ids.first)
          : await work.client.calendarEvents.batchDelete(ids: ids);
      session.touch(_topics);
    }, done: t('Event deleted.', 'Événement supprimé.'));
    if (gone) bench.close();
  }

  Widget _agenda(BuildContext context, List<SchoolEvents> shown, String today) {
    final t = context.t;
    if (shown.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_outlined,
        title: events.isEmpty
            ? t('Nothing planned yet', 'Rien de prévu pour le moment')
            : t('Nothing matches these filters', 'Aucun résultat avec ces filtres'),
        detail: events.isEmpty
            ? t(
                'Add public holidays, school holidays and events so timetables and families follow them.',
                'Ajoutez les jours fériés, les vacances et les événements : emplois du temps et familles en tiennent compte.',
              )
            : null,
        action: events.isEmpty
            ? null
            : OutlinedButton(
                onPressed: () => bench.setFilter({'q': null, 'type': null}),
                child: Text(t('Clear filters', 'Effacer les filtres')),
              ),
      );
    }
    final months = DateFormat.yMMMM(context.lang.code);
    return RecordList<SchoolEvents>(
      items: shown,
      idOf: (e) => e.id,
      labelOf: (e) => e.title,
      groupOf: (e) => toBeginningOfSentenceCase(months.format(dayOf(e.from)!)),
      selectedId: bench.selectedId,
      onOpen: (e) => bench.openId(e.id),
      columns: [
        Col(
          label: t('Event', 'Événement'),
          flex: 4,
          cell: (_, e) => TwoLine(e.title, _span(context, e)),
        ),
        Col(
          label: t('Kind', 'Type'),
          width: 150,
          from: 560,
          cell: (_, e) => StatusPill(
            t(e.kind.label.$1, e.kind.label.$2),
            tone: switch (e.kind) {
              EventKind.holiday => Tone.warn,
              EventKind.vacation => Tone.info,
              EventKind.ceremony => Tone.primary,
              EventKind.closure => Tone.danger,
            },
          ),
        ),
        Col(
          label: t('For', 'Pour'),
          flex: 2,
          from: 700,
          cell: (context, e) => Cell(_for(context, e)),
        ),
        Col(
          label: t('Classes', 'Cours'),
          width: 120,
          from: 820,
          cell: (_, e) =>
              Cell(e.closed ? t('No classes', 'Pas de cours') : t('As usual', 'Maintenus')),
        ),
      ],
    );
  }

  void _export(BuildContext context, List<SchoolEvents> shown) {
    final t = context.t;
    downloadCsv('calendar.csv', [
      [
        t('From', 'Du'),
        t('To', 'Au'),
        t('Starts', 'Début'),
        t('Ends', 'Fin'),
        t('Place', 'Lieu'),
        t('Kind', 'Type'),
        t('Title', 'Titre'),
        t('For', 'Pour'),
      ],
      for (final e in shown)
        [
          e.from,
          e.to,
          e.first['startTime'],
          e.first['endTime'],
          e.first['location'],
          t(e.kind.label.$1, e.kind.label.$2),
          e.title,
          _for(context, e),
        ],
    ]);
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.bench,
    required this.month,
    required this.events,
    required this.today,
    required this.range,
    required this.onDay,
  });
  final Bench bench;
  final String month, today;
  final List<SchoolEvents> events;
  final (String, String) range;
  final ValueChanged<String>? onDay;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final first = dayOf('$month-01')!;
    final last = DateTime.utc(first.year, first.month + 1, 0);
    final terms = [
      for (final p in context.work.periods)
        if (p.s('startDate').compareTo('${dayKey(last)}T99') <= 0 &&
            p.s('endDate').compareTo(dayKey(first)) >= 0)
          '${p['name']} · ${lang.day(p.opt('startDate'))} – ${lang.day(p.opt('endDate'))}',
    ];
    String shift(int by) => dayKey(DateTime.utc(first.year, first.month + by)).substring(0, 7);
    final weeks = [for (var day = mondayOf(first); !day.isAfter(last); day = addDays(day, 7)) day];
    void go(String to) => bench.setFilter({'month': to});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.xs,
          children: [
            IconButton(
              tooltip: t('Previous month', 'Mois précédent'),
              onPressed: shift(-1).compareTo(range.$1.substring(0, 7)) < 0
                  ? null
                  : () => go(shift(-1)),
              icon: const Icon(Icons.chevron_left),
            ),
            SizedBox(
              width: 170,
              child: Semantics(
                liveRegion: true,
                child: Text(
                  toBeginningOfSentenceCase(DateFormat.yMMMM(lang.code).format(first)),
                  style: context.type.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            IconButton(
              tooltip: t('Next month', 'Mois suivant'),
              onPressed: shift(1).compareTo(range.$2.substring(0, 7)) > 0
                  ? null
                  : () => go(shift(1)),
              icon: const Icon(Icons.chevron_right),
            ),
            if (month != today.substring(0, 7) &&
                today.compareTo(range.$1) >= 0 &&
                today.compareTo(range.$2) <= 0)
              TextButton(
                onPressed: () => go(today.substring(0, 7)),
                child: Text(t('This month', 'Ce mois-ci')),
              ),
            const SizedBox(width: Gap.sm),
            Text(terms.join('   '), style: context.type.bodySmall),
          ],
        ),
        const SizedBox(height: Gap.sm),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final key in weekdayKeys)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 4),
                    child: Text(
                      weekdayName(key, t),
                      style: context.type.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.ed.line),
                  left: BorderSide(color: context.ed.line),
                ),
              ),
              child: Column(children: [for (final week in weeks) _week(context, week)]),
            ),
          ),
        ),
      ],
    );
  }

  /// A week and its events as bars. Each bar keeps one lane for the whole week.
  Widget _week(BuildContext context, DateTime monday) {
    final t = context.t;
    final days = [for (var i = 0; i < 7; i++) dayKey(addDays(monday, i))];
    final lanes = <List<SchoolEvents>>[];
    final placed = <(SchoolEvents, int)>[];
    for (final e in events.where((e) => e.meets(days.first, days.last))) {
      var lane = lanes.indexWhere((l) => !l.any((o) => o.meets(e.from, e.to)));
      if (lane < 0) {
        lanes.add([]);
        lane = lanes.length - 1;
      }
      lanes[lane].add(e);
      placed.add((e, lane));
    }
    const head = 30.0, bar = 26.0;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final height = head * scale + (lanes.length < 2 ? 2 : lanes.length) * bar * scale + 8;
    return LayoutBuilder(
      builder: (context, box) {
        final cell = box.maxWidth / 7;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              for (final (i, day) in days.indexed)
                Positioned(
                  left: cell * i,
                  width: cell,
                  top: 0,
                  bottom: 0,
                  child: _day(context, day, weekend: i > 4),
                ),
              for (final (e, lane) in placed)
                () {
                  final from = days.indexWhere((d) => e.covers(d));
                  final to = days.lastIndexWhere((d) => e.covers(d));
                  final (soft, ink) = _paint(context, e.kind);
                  return Positioned(
                    left: cell * from + 3,
                    width: cell * (to - from + 1) - 6,
                    top: head * scale + lane * bar * scale,
                    height: (bar - 4) * scale,
                    child: Semantics(
                      button: true,
                      label: '${e.title}, ${t(e.kind.label.$1, e.kind.label.$2)}',
                      excludeSemantics: true,
                      child: Material(
                        color: soft,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(e.from == days[from] ? 6 : 0),
                          right: Radius.circular(e.to == days[to] ? 6 : 0),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => bench.openId(e.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                [?e.first.opt('startTime'), e.title].join(' '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.bodySmall!.copyWith(
                                  color: ink,
                                  fontWeight: e.records.any((r) => r.id == bench.selectedId)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
        );
      },
    );
  }

  Widget _day(BuildContext context, String day, {required bool weekend}) {
    final t = context.t;
    final inside = day.startsWith(month);
    final open = day.compareTo(range.$1) >= 0 && day.compareTo(range.$2) <= 0;
    final add = onDay == null || !open ? null : () => onDay!(day);
    final now = day == today;
    return Semantics(
      button: add != null,
      label: add == null
          ? context.lang.longDay(day)
          : t(
              'New event on ${context.lang.longDay(day)}',
              'Nouvel événement le ${context.lang.longDay(day)}',
            ),
      excludeSemantics: true,
      child: Material(
        color: !open || weekend ? context.ed.fill : context.ed.surface,
        shape: Border(
          right: BorderSide(color: context.ed.line),
          bottom: BorderSide(color: context.ed.line),
        ),
        child: InkWell(
          onTap: add,
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: now
                  ? BoxDecoration(
                      color: context.ed.primary,
                      borderRadius: BorderRadius.circular(Corner.control),
                    )
                  : null,
              child: Text(
                '${int.parse(day.substring(8))}',
                style: context.type.bodySmall!.copyWith(
                  color: now
                      ? context.ed.onPrimary
                      : inside
                      ? context.ed.ink
                      : context.ed.muted,
                  fontWeight: now ? FontWeight.w700 : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventForm extends StatelessWidget {
  const _EventForm(this.bench, this.event, this.day, {super.key});
  final Bench bench;
  final SchoolEvents? event;

  /// The day pressed in the month, for a new event.
  final String? day;

  @override
  Widget build(BuildContext context) => FormRead<List<Json>>(
    bench,
    load: context.book.classes,
    builder: (context, classes) {
      final t = context.t;
      final work = context.work;
      final session = context.session;
      final start = work.year!.s('startDate').split('T').first;
      final end = work.year!.s('endDate').split('T').first;
      final today = schoolToday(work);
      final first =
          event?.from ??
          (dayOf(day) != null
              ? day!
              : today.compareTo(start) < 0
              ? start
              : today.compareTo(end) > 0
              ? end
              : today);
      final levels = {for (final c in classes) c.id: c.s('gradeName')};
      return FormPanel.on(
        bench,
        title: event == null ? t('New event', 'Nouvel événement') : t('Edit', 'Modifier'),
        subtitle: event == null ? null : Text(event!.title),
        submit: event == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
        done: t('Calendar updated.', 'Calendrier mis à jour.'),
        allowUnchanged: false,
        items: [
          // The server keeps them but does not send them back, so saving
          // replaces them with what this form holds.
          if (event != null)
            NoteItem(
              t(
                'The hours and the place already recorded cannot be shown here. Enter them again, or saving removes them.',
                'Les heures et le lieu déjà enregistrés ne peuvent pas s’afficher ici. Saisissez-les à nouveau, sinon l’enregistrement les efface.',
              ),
              tone: Tone.warn,
            ),
          TextItem('title', t('Title', 'Titre'), initial: event?.title ?? '', max: 160),
          ChoiceItem(
            'kind',
            t('Kind', 'Type'),
            initial: event?.kind.name ?? 'holiday',
            options: {for (final k in EventKind.values) k.name: t(k.label.$1, k.label.$2)},
          ),
          PairItem(
            DateItem(
              'from',
              t('First day', 'Premier jour'),
              initial: first,
              first: start,
              last: end,
            ),
            DateItem(
              'to',
              t('Last day', 'Dernier jour'),
              initial: event?.to ?? first,
              first: start,
              last: end,
            ),
          ),
          PairItem(
            TimeItem(
              'startTime',
              t('Starts at', 'Début'),
              initial: event?.first.opt('startTime') ?? '',
              required: false,
            ),
            TimeItem(
              'endTime',
              t('Ends at', 'Fin'),
              initial: event?.first.opt('endTime') ?? '',
              required: false,
            ),
          ),
          TextItem(
            'location',
            t('Place', 'Lieu'),
            initial: event?.first.s('location') ?? '',
            required: false,
          ),
          TextItem(
            'description',
            t('Notes', 'Notes'),
            initial: event?.first.s('description') ?? '',
            required: false,
            lines: 3,
          ),
          ToggleItem(
            'closed',
            t('No classes on these days', 'Pas de cours ces jours-là'),
            initial: event?.closed ?? true,
            when: (values) => values['kind'] != EventKind.ceremony.name,
          ),
          if (event?.forLevel ?? false)
            NoteItem(
              t(
                'This event is for a whole grade level and stays so.',
                'Cet événement concerne tout un niveau et le reste.',
              ),
            )
          else ...[
            ChoiceItem(
              'scope',
              t('For', 'Pour'),
              initial: event == null || event!.wholeSchool ? 'school' : 'classes',
              options: {
                'school': t('Whole school', 'Toute l’école'),
                'classes': t('Some classes', 'Certaines classes'),
              },
            ),
            CustomItem(
              'classes',
              t('Classes', 'Classes'),
              initial: event?.scopes.toList() ?? const <String>[],
              when: (values) => values['scope'] == 'classes',
              check: (value) => (value as List? ?? const []).isEmpty
                  ? t('Choose at least one class.', 'Choisissez au moins une classe.')
                  : null,
              builder: (context, value, onChanged, _) {
                final now = (value as List? ?? const []).cast<String>().toSet();
                return Checklist(
                  options: {
                    for (final c in classes) c.id: c.s('name'),
                    for (final id in now)
                      if (!levels.containsKey(id)) id: t('Another class', 'Autre classe'),
                  },
                  value: now,
                  groupOf: (id) => levels[id] ?? '',
                  onChanged: (next) => onChanged(next.toList()),
                );
              },
            ),
          ],
        ],
        onSubmit: (values) async {
          final from = values.s('from'), to = values.s('to');
          final startTime = values.opt('startTime'), endTime = values.opt('endTime');
          if (from.compareTo(to) > 0) {
            throw Refusal(
              t('The last day is before the first.', 'Le dernier jour précède le premier.'),
            );
          }
          if (endTime != null &&
              (startTime == null || from == to && startTime.compareTo(endTime) >= 0)) {
            throw Refusal(
              t('Check the start and end times.', 'Vérifiez les heures de début et de fin.'),
            );
          }
          final form = '${values[PanelForm.identity]}';
          final kind = EventKind.values.byName(values.s('kind'));
          final level = event?.forLevel ?? false;
          final plan = SchoolEvents.plan(
            before: event?.records ?? const [],
            values: {
              'schoolId': work.schoolId,
              'academicYearId': work.yearId,
              'title': values.s('title'),
              'description': values.opt('description'),
              'location': values.opt('location'),
              'startDate': from,
              'endDate': to,
              'startTime': startTime,
              'endTime': endTime,
              'kind': kind.wire,
              'isNonSchoolDay': kind != EventKind.ceremony && values['closed'] == true,
            },
            scopeKind: level
                ? 'grade_level'
                : values['scope'] == 'classes'
                ? 'class_group'
                : 'school',
            scopes: level
                ? event!.scopes
                : (values['classes'] as List? ?? const []).cast<String>().toSet(),
            newId: (scope) => session.idFor('$form-$scope'),
            createdAt: session.momentOf(form),
          );
          final api = work.client.calendarEvents;
          if (plan.save.length == 1) {
            await api.save(plan.save.single);
          } else if (plan.save.isNotEmpty) {
            await api.batchSave(entities: plan.save);
          }
          if (plan.remove.isNotEmpty) await api.batchDelete(ids: plan.remove);
          session.touch(_topics);
        },
      );
    },
  );
}
