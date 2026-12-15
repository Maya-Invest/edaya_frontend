// Local interactive specimens. No network, routes, session or API clients.
import 'package:edaya_admin/design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';

void main() {
  final args = Uri.base.queryParameters;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        SfGlobalLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('fr')],
      locale: Locale(args['lang'] == 'fr' ? 'fr' : 'en'),
      theme: edayaWebTheme(dark: args['dark'] == 'true'),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(Desk.group),
          child: args['view'] == 'calendar'
              ? const _CalendarExample()
              : const _TableExample(),
        ),
      ),
    ),
  );
}

class _CalendarExample extends StatefulWidget {
  const _CalendarExample();
  @override
  State<_CalendarExample> createState() => _CalendarExampleState();
}

class _CalendarExampleState extends State<_CalendarExample> {
  final today = DateUtils.dateOnly(DateTime.now().toUtc());
  late DateTime day = today;
  DeskCalendarView mode = DeskCalendarView.month;
  @override
  Widget build(BuildContext context) {
    final fr = Localizations.localeOf(context).languageCode == 'fr';
    final labels = (
      month: fr ? 'Mois' : 'Month',
      week: fr ? 'Semaine' : 'Week',
      today: fr ? 'Aujourd’hui' : 'Today',
      allDay: fr ? 'Journée' : 'All day',
      empty: fr ? 'Aucun événement ce jour.' : 'No events on this date.',
      previousWeek: fr ? 'Semaine précédente' : 'Previous week',
      nextWeek: fr ? 'Semaine suivante' : 'Next week',
      count: (int n) => fr
          ? '$n événement${n == 1 ? "" : "s"}'
          : '$n event${n == 1 ? "" : "s"}',
    );
    return DeskCalendar(
      selected: day,
      today: today,
      zone: 'Africa/Abidjan · UTC',
      view: mode,
      labels: labels,
      events: [
        DeskEvent(
          id: 'assembly',
          day: today,
          title: fr ? 'Accueil des familles' : 'Family welcome',
          detail: fr ? 'Hall principal' : 'Main hall',
          tone: DeskTone.success,
        ),
        DeskEvent(
          id: 'council',
          day: today,
          title: fr ? 'Conseil de classe' : 'Class council',
          detail: fr ? 'Salle 12' : 'Room 12',
          startMinute: 540,
          endMinute: 600,
        ),
        DeskEvent(
          id: 'training',
          day: today,
          title: fr ? 'Formation pédagogique' : 'Teacher training',
          detail: fr ? 'Bibliothèque' : 'Library',
          startMinute: 570,
          endMinute: 645,
          tone: DeskTone.warning,
        ),
        for (final n in [-7, -4, -2, -1, 1, 2, 4, 6, 9, 14])
          DeskEvent(
            id: 'period-$n',
            day: DateUtils.addDaysToDate(today, n),
            title: n.isEven
                ? (fr ? 'Mathématiques' : 'Mathematics')
                : (fr ? 'Sciences' : 'Science'),
            detail: fr ? 'Salle 4' : 'Room 4',
            startMinute: 480 + 60 * (n % 5),
            endMinute: 540 + 60 * (n % 5),
            tone: n.isEven ? DeskTone.info : DeskTone.success,
          ),
      ],
      onSelect: (d) => setState(() => day = d),
      onView: (v) => setState(() => mode = v),
      onOpen: (event) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(event.title),
          scrollable: true,
          content: Text(
            [
              MaterialLocalizations.of(ctx).formatFullDate(event.day),
              '${event.time(labels.allDay)} · Africa/Abidjan',
              event.detail,
            ].join('\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _SampleRows extends DataGridSource {
  static const records = [
    ['École des Lilas', 'Abidjan', 'Active'],
    ['Collège des Palmiers', 'Bouaké', 'Active'],
    ['Groupe scolaire du Lac', 'Man', 'Suspended'],
  ];
  @override
  final rows = [
    for (final record in records)
      DataGridRow(
        cells: [
          for (final (i, value) in record.indexed)
            DataGridCell<String>(columnName: '$i', value: value),
        ],
      ),
  ];
  @override
  DataGridRowAdapter buildRow(DataGridRow row) => DataGridRowAdapter(
    cells: [
      for (final c in row.getCells())
        Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
          child: c.columnName == '2'
              ? DeskStatus(
                  c.value,
                  tone: c.value == 'Active'
                      ? DeskTone.success
                      : DeskTone.danger,
                )
              : Text(c.value),
        ),
    ],
  );
}

class _TableExample extends StatefulWidget {
  const _TableExample();
  @override
  State<_TableExample> createState() => _TableExampleState();
}

class _TableExampleState extends State<_TableExample> {
  final source = _SampleRows();
  @override
  void dispose() {
    source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (ctx, box) {
      if (!Desk.showGrid(box.maxWidth, 3, MediaQuery.textScalerOf(context))) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in _SampleRows.records) ...[
              Text(r[0], style: Theme.of(context).textTheme.titleMedium),
              Text(r[1]),
              DeskStatus(
                r[2],
                tone: r[2] == 'Active' ? DeskTone.success : DeskTone.danger,
              ),
              const Divider(height: Desk.section),
            ],
          ],
        );
      }
      return DeskDataGrid(
        source: source,
        columns: [
          for (final (i, title) in ['School', 'City', 'Access'].indexed)
            GridColumn(
              columnName: '$i',
              width: box.maxWidth * (i == 0 ? 0.46 : 0.27),
              label: Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
        ],
      );
    },
  );
}
