import 'dart:async';
import 'dart:math' show max;

import 'package:edaya_workbench/edaya_workbench.dart' show isDay;
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../../core/errors.dart';
import '../../core/school_dates.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../setup/school.dart' show ScheduleRule;
import 'generation_service.dart';

/// The numbers a run may change for one subject of one class.
enum Load {
  weekly('periodsPerWeek'),
  least('minPeriodSpan'),
  most('maxPeriodSpan');

  const Load(this.key);
  final String key;
}

/// How one automatic timetable is to be made.
class RunSettings {
  const RunSettings({
    required this.from,
    required this.to,
    required this.mode,
    required this.gap,
    required this.rules,
    required this.first,
  });

  final String from, to, mode;

  /// Days between two lessons of one subject.
  final int gap;
  final Set<ScheduleRule> rules;

  /// The times to fill first.
  final List<String> first;

  RunSettings copy({
    String? from,
    String? to,
    String? mode,
    int? gap,
    Set<ScheduleRule>? rules,
    List<String>? first,
  }) => RunSettings(
    from: from ?? this.from,
    to: to ?? this.to,
    mode: mode ?? this.mode,
    gap: gap ?? this.gap,
    rules: rules ?? this.rules,
    first: first ?? this.first,
  );

  Map<String, Object?> toJson() => {
    'from': from,
    'to': to,
    'mode': mode,
    'gap': gap,
    'rules': [for (final rule in rules) rule.name],
    'first': first,
  };

  static RunSettings? read(Object? raw) => raw is Map
      ? RunSettings(
          from: '${raw['from']}',
          to: '${raw['to']}',
          mode: '${raw['mode']}',
          gap: raw['gap'] as int? ?? 0,
          rules: {
            for (final rule in ScheduleRule.values)
              if ((raw['rules'] as List? ?? const []).contains(rule.name)) rule,
          },
          first: [for (final id in raw['first'] as List? ?? const []) '$id'],
        )
      : null;
}

/// Prepares and runs automatic timetables. What is prepared stays in this tab
/// until it has run.
class Planner extends LevitController with LevitTasksMixin, LevitTimeMixin {
  Planner(this.session);
  final Session session;
  late final service = GenerationService(session.desk);
  late final _drafts = TabDrafts(session);

  /// The rules a run can carry. Clashes are the school's own rule.
  static const rules = [
    ScheduleRule.workload,
    ScheduleRule.breaks,
    ScheduleRule.unassigned,
    ScheduleRule.homeroom,
  ];

  late final _data = own(LxVar<PlanningData?>(null, isSensitive: true));
  late final _failure = own(LxVar<Object?>(null));
  late final _settings = own(LxVar<RunSettings?>(null));
  late final _left = own(LxVar<Set<String>>(const {}));
  late final _loads = own(LxVar<Map<String, String>>(const {}));
  late final _report = own(LxVar<Json?>(null, isSensitive: true));
  late final _elapsed = own(LxVar<int?>(null));

  PlanningData? get data => _data();
  Object? get failure => _failure();
  RunSettings get settings => _settings()!;
  Json? get report => _report();

  /// Seconds since the run began. Null when none is running.
  int? get elapsed => _elapsed();

  List<Json> get periods => session.desk.periods;
  String get yearStart => session.desk.year?.day('startDate') ?? '';
  String get yearEnd => session.desk.year?.day('endDate') ?? '';

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  RunSettings _defaults(Json school, PlanningData data) {
    final today = schoolToday(session.desk);
    final term = periods
        .where(
          (p) => p.day('startDate').compareTo(today) <= 0 && p.day('endDate').compareTo(today) >= 0,
        )
        .firstOrNull;
    final known = {for (final slot in data.periods) slot.id};
    return RunSettings(
      from: term?.day('startDate') ?? yearStart,
      to: term?.day('endDate') ?? yearEnd,
      mode: school.opt('timetableGenerationMode') ?? 'weekly',
      gap: school.i('timetableMinDayGapSameSubject'),
      rules: {
        for (final rule in rules)
          if (rule.of(school)) rule,
      },
      first: [
        for (final id in school.strings('timetablePreferredPeriodDefinitionIds'))
          if (known.contains(id)) id,
      ],
    );
  }

  Future<void> load() => runLatestOrNull<void>('read', (task) async {
    _failure.value = null;
    try {
      final data = await service.load();
      if (task.isCancelled || isClosed) return;
      if (!SchoolDates.ordered(yearStart, yearEnd)) {
        throw const FormatException('Academic year');
      }
      final kept = _drafts.read('planner');
      Levit.batch(() {
        _data.value = data;
        _settings.value = RunSettings.read(kept?['settings']) ?? _defaults(data.school, data);
        _left.value = {for (final id in kept?['left'] as List? ?? const []) '$id'};
        _loads.value = {
          for (final MapEntry(:key, :value) in (kept?['loads'] as Map? ?? const {}).entries)
            '$key': '$value',
        };
      });
    } catch (error) {
      if (!task.isCancelled && !isClosed) _failure.value = error;
    }
  }, metadata: privateTask);

  void _keep() => _drafts.write('planner', {
    'settings': _settings.value!.toJson(),
    'left': [..._left.value],
    'loads': _loads.value,
  });

  /// Forgets what was prepared and starts from the school's own rules.
  void reset() {
    _drafts.write('planner', null);
    Levit.batch(() {
      _settings.value = _defaults(_data.value!.school, _data.value!);
      _left.value = const {};
      _loads.value = const {};
      _report.value = null;
    });
  }

  void set(RunSettings next) {
    _settings.value = next;
    _report.value = null;
    _keep();
  }

  // --------------------------------------------------------------- classes

  bool takes(String classId) => !_left().contains(classId);
  Set<String> get taken => {
    for (final row in data!.classes)
      if (takes(row.id)) row.id,
  };

  void take(Set<String> ids) {
    _left.value = {
      for (final row in _data.value!.classes)
        if (!ids.contains(row.id)) row.id,
    };
    _report.value = null;
    _keep();
  }

  List<Json> subjectsOf(String classId) => [
    for (final row in data!.subjects)
      if (row['classGroupId'] == classId) row,
  ];

  // ----------------------------------------------------------------- loads

  String typed(String subject, Load load) => _loads()['$subject.${load.key}'] ?? '';

  void type(String subject, Load load, String value) {
    final text = value.trim();
    final next = {..._loads.value};
    text.isEmpty ? next.remove('$subject.${load.key}') : next['$subject.${load.key}'] = text;
    _loads.value = next;
    _report.value = null;
    _keep();
  }

  /// What applies when nothing is typed.
  int? usual(Json subject, Load load) =>
      switch (subject.n(load.key)?.toInt()) {
        final number? when number > 0 => number,
        _ => null,
      } ??
      switch (load) {
        // The server works a missing number out from the coefficient.
        Load.weekly => switch (subject.n('coefficient')) {
          final weight? when weight > 0 => max(weight.round() + 1, 2),
          _ => null,
        },
        Load.least => data!.school.n('timetableMinPeriodSpan')?.toInt(),
        Load.most => data!.school.n('timetableMaxPeriodSpan')?.toInt(),
      };

  int? _typed(String subject, Load load) => int.tryParse(typed(subject, load));
  int? applied(Json subject, Load load) => _typed(subject.id, load) ?? usual(subject, load);

  /// A lesson of this subject would have nobody to give it.
  bool teacherless(Json subject) =>
      subject.s('teacher').isEmpty && applied(subject, Load.weekly) != 0;

  /// The server refuses a run in which nobody can give some lessons.
  bool get unstaffed =>
      !settings.rules.contains(ScheduleRule.unassigned) &&
      !settings.rules.contains(ScheduleRule.homeroom) &&
      taken.any((id) => gaps(id).teacherless > 0);

  /// It also refuses one in which a subject has no number at all.
  bool get stuck => unstaffed || taken.any((id) => gaps(id).unset > 0);

  bool fits(Json subject) {
    for (final load in Load.values) {
      final text = typed(subject.id, load);
      if (text.isEmpty) continue;
      final value = int.tryParse(text);
      final least = load == Load.weekly ? 0 : 1;
      if (value == null || value < least || value > 999) return false;
    }
    return (applied(subject, Load.least) ?? 1) <= (applied(subject, Load.most) ?? 1);
  }

  /// Lessons asked for in a week.
  int weekly(String classId) =>
      subjectsOf(classId).fold(0, (sum, row) => sum + (applied(row, Load.weekly) ?? 0));

  int get slots => data!.periods.length;

  /// What would keep a class from getting a full timetable.
  ({int teacherless, int unset, int wrong, int over}) gaps(String classId) {
    final rows = subjectsOf(classId);
    final asked = weekly(classId);
    return (
      teacherless: rows.where(teacherless).length,
      unset: rows.where((row) => applied(row, Load.weekly) == null).length,
      wrong: rows.where((row) => !fits(row)).length,
      over: asked > slots ? asked - slots : 0,
    );
  }

  bool get ready =>
      taken.isNotEmpty && slots > 0 && elapsed == null && taken.every((id) => gaps(id).wrong == 0);

  /// The dates are days of the school year, in order.
  bool get dated {
    final RunSettings(:from, :to) = settings;
    return isDay(from) &&
        isDay(to) &&
        from.compareTo(to) <= 0 &&
        from.compareTo(yearStart) >= 0 &&
        to.compareTo(yearEnd) <= 0;
  }

  // --------------------------------------------------------------- running

  Json _command() {
    final settings = _settings.value!;
    final chosen = taken;
    return {
      'academicYearId': session.desk.yearId,
      'startDate': settings.from,
      'endDate': settings.to,
      'classGroupIds': [...chosen],
      'options': {
        'generationMode': settings.mode,
        'preferredPeriodDefinitionIds': settings.first,
        'minDayGapSameSubject': settings.gap,
        'enforceWorkloadFulfillment': settings.rules.contains(ScheduleRule.workload),
        'excludeBreakSlots': settings.rules.contains(ScheduleRule.breaks),
        'allowUnassignedTeacherPlacements': settings.rules.contains(ScheduleRule.unassigned),
        'useHomeroomTeacherFallback': settings.rules.contains(ScheduleRule.homeroom),
      },
      'placementParameters': {
        for (final load in Load.values)
          '${load.key}ByClassSubjectId': {
            for (final row in _data.value!.subjects)
              if (chosen.contains(row['classGroupId'])) row.id: ?_typed(row.id, load),
          },
      },
    };
  }

  /// Whether [report] is a proposal. Nothing of it is in the timetables yet.
  bool get proposed => report?.opt('revision') != null;

  /// Classes of the report that do not get every lesson asked for.
  List<Json> get incomplete => [
    for (final row in report?.list('classGroups') ?? const <Json>[])
      if (row.list('unmetWorkloads').isNotEmpty) row,
  ];

  /// The school wants all or nothing, and something does not fit.
  bool get blocked =>
      proposed && settings.rules.contains(ScheduleRule.workload) && incomplete.isNotEmpty;

  /// Works out the lessons and shows them. Nothing is written.
  Future<void> propose(Translate t) => _ask(
    {..._command(), 'preview': true},
    lost: t(
      'No answer came back. Nothing was written, so you can start again.',
      'Aucune réponse reçue. Rien n’a été enregistré : vous pouvez relancer.',
    ),
  );

  /// Asks again without the rule that every subject gets all its lessons, as
  /// for a week that the end of the year cuts short.
  Future<void> waive(Translate t) {
    set(settings.copy(rules: {...settings.rules}..remove(ScheduleRule.workload)));
    return propose(t);
  }

  /// Writes the proposal, if the school is still as it was.
  Future<void> accept(Translate t) async {
    await _ask(
      {..._command(), 'expectedRevision': _report.value!.s('revision')},
      touches: const ['timetable'],
      lost: t(
        'No answer came back. The lessons may already be there: look at a timetable before starting again.',
        'Aucune réponse reçue. Les cours sont peut-être déjà créés : consultez un emploi du temps avant de relancer.',
      ),
    );
    if (!isClosed) _drafts.write('planner', null);
  }

  /// Leaves the proposal to change what was asked.
  void withdraw() => _report.value = null;

  Future<void> _ask(Json body, {required String lost, List<String> touches = const []}) async {
    final chosen = {...body['classGroupIds'] as List};
    final clock = Stopwatch()..start();
    _elapsed.value = 0;
    startInterval(
      'elapsed',
      const Duration(seconds: 1),
      (_) => _elapsed.value = clock.elapsed.inSeconds,
    );
    try {
      final report = await session.run('generate-school-timetable', body, touches: touches);
      if (isClosed) return;
      if (report['academicYearId'] != body['academicYearId'] ||
          report.list('classGroups').any((row) => !chosen.contains(row['classGroupId'])) ||
          report.strings('skippedClassGroupIds').any((id) => !chosen.contains(id)) ||
          (body['preview'] == true) != (report.opt('revision') != null)) {
        throw const FormatException('Another scope');
      }
      _report.value = report;
    } catch (error) {
      if (refused(error) || error is FormatException) rethrow;
      throw Refusal(lost);
    } finally {
      if (!isClosed) {
        cancelTimer('elapsed');
        _elapsed.value = null;
      }
    }
  }

  Json? resultOf(String classId) =>
      report?.list('classGroups').where((row) => row['classGroupId'] == classId).firstOrNull;
}
