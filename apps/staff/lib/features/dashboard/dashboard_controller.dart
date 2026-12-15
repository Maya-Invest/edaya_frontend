import 'package:intl/intl.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';

typedef Metric = (String, Object?);
typedef DashboardLink = ({String label, String value, Uri? uri});
typedef DashboardSummary = ({
  String updated,
  bool missingPeriod,
  List<DashboardLink> actions,
  List<DashboardLink> metrics,
  List<(String, List<Metric>, Uri?)> groups,
  List<({String name, String description, String? classId})> classes,
});

class DashboardController extends ReadController<Json> {
  DashboardController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  @override
  bool get canLoad => work.year != null;
  late final periods = [
    for (final p in schoolPeriods(work))
      (
        id: p['id'] as String,
        label: p['name'] as String,
        dates:
            "${p['startDate'].split('T').first} – ${p['endDate'].split('T').first}",
      ),
  ];

  List<Json> get _classes =>
      scope?.findOrNull<ShellDataController>()?.classes ?? const [];
  Uri? target(WorkspaceLink link, {String? id}) {
    if (!current ||
        !WorkspaceNavigation.enabledLinks.contains(link) ||
        !link.allows(work.can)) {
      return null;
    }
    if (link.module == WorkspaceModule.classes) {
      final row = _classes.where((c) {
        if (id != null && id != c['id']) return false;
        if (link == WorkspaceLink.attendance &&
            c['attendanceMode'] != 'daily') {
          return false;
        }
        final context = ClassContext(
          work,
          c['id'],
          c['gradeLevelId'] ?? '',
          c['name'],
        );
        if (link == WorkspaceLink.classStudents) {
          return context.allows('STUDENT_READ');
        }
        return link.grants.any(
          (p) =>
              context.allows(p, anySubject: link == WorkspaceLink.evaluations),
        );
      }).firstOrNull;
      return row == null ? null : link.uri(classId: row['id']);
    }
    return link == WorkspaceLink.structure
        ? Uri(path: '/configuration/structure/details')
        : link.uri();
  }

  Uri? action(String key) => switch (key) {
    'pending_student_photos' => target(
      WorkspaceLink.students,
    )?.replace(queryParameters: {'photoReview': 'pending'}),
    'pending_justifications' => target(WorkspaceLink.students),
    'overdue_fees' => target(WorkspaceLink.billing),
    'high_severity_incidents' => target(WorkspaceLink.events),
    'unpublished_report_cards' => target(WorkspaceLink.structure),
    'incomplete_grading' => target(WorkspaceLink.evaluations),
    _ => null,
  };
  void open(Uri uri) {
    if (!current || shell.router.address.path != '/dashboard') return;
    final link = WorkspaceNavigation.resolve(uri)?.link;
    if (link == null ||
        target(
              link,
              id: link.module == WorkspaceModule.classes
                  ? uri.pathSegments[1]
                  : null,
            )?.path !=
            uri.path) {
      return;
    }
    shell.router.open(uri);
  }

  void openClass(String id) {
    final uri = target(WorkspaceLink.classStudents, id: id);
    if (uri != null) open(uri);
  }

  late final _period = own(
    LxVar<String?>(
      schoolPeriod(work, shell.router.address)?['id'],
      isSensitive: true,
    ),
  );
  String? get period => _period.value;
  Future<void> select(String? id) async {
    if (!current ||
        id == period ||
        id != null && !periods.any((p) => p.id == id)) {
      return;
    }
    rememberSchoolPeriod(work, id);
    _period.value = id;
    await refresh();
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final selected = period;
    final result = await work.client.getSchoolOverview({
      'schoolId': work.schoolId,
      'academicYearId': work.yearId,
      'academicPeriodId': ?selected,
    }, abortTrigger: task.cancelled);
    if (result['schoolId'] != work.schoolId ||
        result['academicYearId'] != work.yearId ||
        result['academicPeriodId'] != null &&
            result['academicPeriodId'] != selected) {
      throw ApiError(403, null);
    }
    return result;
  }

  DashboardSummary summarize(Json data, StaffLabels copy) {
    final t = copy.t;
    final k = data['kpis'];
    final health = data['areaHealth'];
    final academic = health['academics'];
    final finance = health['finance'];
    final currency = work.catalog['school']['financeCurrency'];
    final locale = copy.language;
    String amount(dynamic n) => n == null
        ? '—'
        : '${NumberFormat.decimalPattern(locale).format(num.parse(n.toString()))} $currency';
    String percent(dynamic n) => n == null ? '—' : '$n%';
    final stats = <Metric>[
      (t('Élèves', 'Students'), k['studentCount'] ?? '—'),
      (
        t('Présence du jour', 'Attendance today'),
        percent(k['attendanceRateToday']),
      ),
      (t('Frais en retard', 'Overdue fees'), k['overdueFeeCount'] ?? '—'),
      (
        t('Bulletins à publier', 'Unpublished reports'),
        k['unpublishedReportCardCount'] ?? '—',
      ),
      (t('Incidents ouverts', 'Open incidents'), k['openIncidentCount'] ?? '—'),
    ];
    const links = [
      WorkspaceLink.students,
      WorkspaceLink.attendance,
      WorkspaceLink.billing,
      WorkspaceLink.structure,
      WorkspaceLink.events,
    ];
    final metrics = <DashboardLink>[
      for (final (index, stat) in stats.indexed)
        (label: stat.$1, value: stat.$2.toString(), uri: target(links[index])),
    ];
    final labels = {
      'overdue_fees': t('Suivre les impayés', 'Review overdue fees'),
      'pending_justifications': t(
        'Vérifier les justificatifs',
        'Review justifications',
      ),
      'unpublished_report_cards': t(
        'Préparer les bulletins',
        'Prepare reports',
      ),
      'incomplete_grading': t('Compléter les notes', 'Finish grading'),
      'high_severity_incidents': t(
        'Traiter les incidents graves',
        'Review severe incidents',
      ),
      'pending_student_photos': t(
        'Voir les photos en attente',
        'View pending portraits',
      ),
    };
    final actions = <DashboardLink>[
      for (final item in rows(data['actionItems']))
        if (labels.containsKey(item['key']) && action(item['key']) != null)
          (
            label: labels[item['key']]!,
            value: item['key'] == 'pending_student_photos'
                ? item['count'].toString()
                : '',
            uri: action(item['key']),
          ),
    ];
    final kinds = {
      'calendar': t('Calendrier', 'Calendar'),
      'fee_due': t('Échéance', 'Fee due'),
      'report_card_deadline': t('Bulletin', 'Report deadline'),
      'exam': t('Examen', 'Exam'),
      'holiday': t('Jour férié', 'Holiday'),
    };
    final upcoming = rows(data['upcoming']);
    final risks = rows(data['classRiskRows']);

    return (
      updated:
          "${t('Mise à jour', 'Updated')} · ${DateFormat.yMMMd(locale).add_Hm().format(DateTime.parse(data['generatedAt']).toLocal())}",

      missingPeriod: data['academicPeriodId'] == null,
      actions: actions,
      metrics: metrics,
      groups: [
        (
          t('À venir', 'Coming up'),
          [
            for (final item in upcoming)
              (
                [
                  if (item['highlight'] == true) t('Important', 'Important'),
                  ?kinds[item['kind']],
                  item['title'],
                ].join(' · '),
                DateFormat.yMMMd(
                  locale,
                ).format(DateTime.parse(item['date'].split('T').first)),
              ),
          ],
          target(WorkspaceLink.calendar),
        ),
        (
          t('Vie scolaire', 'School life'),
          [
            (
              t('Absences du jour', 'Absent today'),
              health['students']['absencesToday'],
            ),
            (
              t('Justificatifs en attente', 'Pending justifications'),
              health['students']['pendingJustifications'],
            ),
          ],
          target(WorkspaceLink.students),
        ),
        (
          t('Discipline', 'Discipline'),
          [
            (
              t('Incidents graves', 'Severe incidents'),
              health['schoolLife']['highSeverityIncidentCount'],
            ),
            (
              t('Dossiers non résolus', 'Unresolved discipline'),
              health['schoolLife']['unresolvedDisciplineCount'],
            ),
          ],
          target(WorkspaceLink.events),
        ),
        (
          t('Résultats', 'Academics'),
          [
            (
              t('Notes saisies', 'Grading completion'),
              percent(academic['gradingCompletionPercent']),
            ),
            (
              t('Classes incomplètes', 'Incomplete classes'),
              academic['incompleteGradingClassCount'],
            ),
            (
              t('Bulletins publiés', 'Published reports'),
              academic['publishedReportCards'] == null
                  ? '—'
                  : [
                      academic['publishedReportCards'],
                      ?academic['totalReportCards'],
                    ].join(' / '),
            ),
          ],
          target(WorkspaceLink.structure),
        ),
        (
          t('Finances', 'Finance'),
          [
            (
              t('Montant en retard', 'Overdue balance'),
              amount(finance['overdueAmount']),
            ),
            (
              t('Élèves débiteurs', 'Students with a balance'),
              finance['studentsWithBalance'],
            ),
            (
              [
                t('Règlements récents', 'Recent payments'),
                ?finance['recentPaymentCount'],
              ].join(' · '),
              amount(finance['recentPaymentAmount']),
            ),
          ],
          target(WorkspaceLink.billing),
        ),
      ],
      classes: [
        for (final r in risks)
          (
            name: r['className'] as String,
            classId:
                target(WorkspaceLink.classStudents, id: r['classGroupId']) !=
                    null
                ? r['classGroupId'] as String?
                : null,
            description: <String>[
              if (r['coordinatorName'] != null) r['coordinatorName'],
              t(
                "Présence ${percent(r['attendanceRateToday'])}",
                "Attendance ${percent(r['attendanceRateToday'])}",
              ),
              t(
                "Notes ${percent(r['gradingCompletionPercent'])}",
                "Grading ${percent(r['gradingCompletionPercent'])}",
              ),
              t(
                "Impayés ${r['overdueFeeCount'] ?? '—'}",
                "Overdue ${r['overdueFeeCount'] ?? '—'}",
              ),
              t(
                "Incidents ${r['openIncidentCount'] ?? '—'}",
                "Incidents ${r['openIncidentCount'] ?? '—'}",
              ),
              switch (r['riskLevel']) {
                'normal' => t('Normal', 'Normal'),
                'watch' => t('À surveiller', 'Watch'),
                'needs_action' => t('Intervention requise', 'Action required'),
                _ => '—',
              },
            ].join(' · '),
          ),
      ],
    );
  }
}
