import '../../core/class_context.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';

/// Which classes a task on Today is about, and where such a class opens.
enum Errand {
  /// No register yet although others have one today.
  register('attendance'),

  /// Marks are missing for the term.
  marks('evaluations'),

  /// Report cards are to be prepared, class by class.
  reports('report-cards'),

  /// Subjects nobody teaches yet, or no class teacher.
  teachers('teaching');

  const Errand(this.tab);
  final String tab;
}

/// The school at one moment. The server answers 0 for what a person may not
/// read, so every figure is kept only when their rights reach it.
class Overview {
  Overview(this.data, this.work, this._classes, [this.posts = const {}]);
  final Json data;
  final Workspace work;
  final Map<String, Json> _classes;

  /// Posts to fill, by class. Empty for people who cannot fill them.
  final Map<String, List<String>> posts;

  static Future<Overview> load(
    Workspace work,
    String? term,
    Future<List<Json>> Function() classes, [
    Future<Map<String, List<String>>> Function()? unstaffed,
  ]) async {
    final (data, rows, posts) = await (
      work.client.runQuery('get-school-overview', {
        'schoolId': work.schoolId,
        'academicYearId': work.yearId,
        'academicPeriodId': ?term,
        'referenceDate': schoolToday(work),
      }),
      // Without them classes only lose the extras of the class page.
      classes().catchError((Object _) => const <Json>[]),
      (unstaffed?.call() ?? Future.value(const <String, List<String>>{})).catchError(
        (Object _) => const <String, List<String>>{},
      ),
    ).wait;
    if (data['schoolId'] != work.schoolId ||
        data['academicYearId'] != work.yearId ||
        data['academicPeriodId'] != term) {
      throw const FormatException('Another scope');
    }
    return Overview(data, work, {for (final row in rows) row.id: row}, posts);
  }

  bool _wide(String permission) =>
      work.scopes(permission).any((scope) => scope is SchoolGrantScope);

  late final bool students = work.can('STUDENT_READ');
  late final bool attendance = work.can('ATTENDANCE_READ');
  late final bool money = _wide('PAYMENT_READ');
  late final bool discipline = _wide('DISCIPLINE_READ');
  late final bool reports = _wide('REPORT_CARD_READ') && data['academicPeriodId'] != null;
  late final bool marks =
      _wide('ASSESSMENT_READ') && _wide('GRADE_READ') && data['academicPeriodId'] != null;

  Json get kpis => data.obj('kpis');
  Json area(String name) => data.obj('areaHealth').obj(name);
  List<Json> get upcoming => data.list('upcoming');

  /// The server names at most five kinds of task, so the photo queue can be
  /// left out on a busy day. It shows once another kind is done.
  int waiting(String key) =>
      data.list('actionItems').where((row) => row['key'] == key).firstOrNull?.i('count') ?? 0;

  late final List<Json> classes = data.list('classRiskRows');

  bool daily(Json row) => _classes[row['classGroupId']]?['attendanceMode'] == 'daily';

  /// A register is missing only on a day school is held, which shows from
  /// the classes that already have one.
  late final List<Json> unregistered =
      !attendance || classes.every((row) => row['attendanceRateToday'] == null)
      ? const []
      : [
          for (final row in classes)
            if (row['attendanceRateToday'] == null && daily(row)) row,
        ];

  late final List<Json> incomplete = [
    if (marks)
      for (final row in classes)
        if (row.n('gradingCompletionPercent') case final done? when done < 100) row,
  ]..sort((a, b) => a.n('gradingCompletionPercent')!.compareTo(b.n('gradingCompletionPercent')!));

  late final List<Json> unstaffed = [
    for (final row in classes)
      if (posts[row['classGroupId']]?.isNotEmpty ?? false) row,
  ];

  /// Whether nothing on this page asks for someone in a class.
  late final bool calm = unregistered.isEmpty && incomplete.isEmpty && unstaffed.isEmpty;

  List<Json> about(Errand? focus) => switch (focus) {
    Errand.register => unregistered,
    Errand.marks => incomplete,
    Errand.teachers => unstaffed,
    _ => classes,
  };

  /// The first section of a class this person may open, or the one asked for.
  String? sectionOf(Json row, List<(String path, List<String> permissions)> tabs, Errand? focus) {
    final known = _classes[row['classGroupId']];
    final group = ClassContext(
      work,
      row.s('classGroupId'),
      known?.s('gradeLevelId') ?? '',
      row.s('className'),
    );
    final open = [
      for (final (path, permissions) in tabs)
        if (permissions.any(group.allowsAny)) path,
    ];
    return open.contains(focus?.tab) ? focus!.tab : open.firstOrNull;
  }
}
