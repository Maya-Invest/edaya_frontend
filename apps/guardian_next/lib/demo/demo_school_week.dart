typedef _Row = Map<String, dynamic>;

const _school = 'demo-school', _year = 'demo-2026';

typedef _Subject = ({
  String key,
  String name,
  String teacher,
  int coefficient,
  List<String> chapters,

  /// Chapters finished, then how far the next one is, in percent.
  int done,
  int ongoing,

  /// Title, date and marks of each pupil of the class, in class order.
  List<(String, String, int, List<num>)> marks,
});

const List<_Subject> _subjects = [
  (
    key: 'francais',
    name: 'Français',
    teacher: 'Koffi Yapi',
    coefficient: 4,
    chapters: ['Le conte', 'Le récit d’aventures', 'Le portrait', 'La poésie'],
    done: 1,
    ongoing: 60,
    marks: [
      ('Rédaction : un conte', '2026-10-08', 20, [13, 12, 15]),
      ('Conjugaison', '2026-10-29', 10, [7.5, 6, 8]),
    ],
  ),
  (
    key: 'anglais',
    name: 'Anglais',
    teacher: 'Grace Mensah',
    coefficient: 2,
    chapters: ['Greetings', 'School life', 'My family'],
    done: 1,
    ongoing: 30,
    marks: [
      ('Vocabulary quiz', '2026-10-15', 20, [17, 14, 11]),
      ('Listening', '2026-11-05', 20, [16, 15, 12]),
    ],
  ),
  (
    key: 'histoire',
    name: 'Histoire-Géographie',
    teacher: 'Serge Kouamé',
    coefficient: 2,
    chapters: ['La préhistoire', 'L’Égypte ancienne', 'Les climats'],
    done: 1,
    ongoing: 80,
    marks: [
      ('Carte de l’Afrique', '2026-10-22', 20, [9.5, 12, 14]),
    ],
  ),
  (
    key: 'svt',
    name: 'Sciences de la vie et de la Terre',
    teacher: 'Mariam Ouattara',
    coefficient: 2,
    chapters: ['Les êtres vivants', 'L’eau', 'Les plantes'],
    done: 0,
    ongoing: 70,
    marks: [
      ('Le cycle de l’eau', '2026-10-27', 20, [14, 15, 10]),
    ],
  ),
  (
    key: 'eps',
    name: 'Éducation physique',
    teacher: 'Jean Tano',
    coefficient: 1,
    chapters: ['Athlétisme', 'Handball'],
    done: 1,
    ongoing: 10,
    marks: [],
  ),
];

/// Weekday, start and end in minutes, subject.
const _week = [
  (1, 480, 540, 'francais'),
  (1, 615, 675, 'anglais'),
  (1, 675, 735, 'histoire'),
  (2, 480, 540, 'svt'),
  (2, 540, 600, 'francais'),
  (2, 660, 720, 'anglais'),
  (2, 840, 900, 'histoire'),
  (3, 480, 540, 'francais'),
  (3, 540, 600, 'svt'),
  (3, 615, 675, 'histoire'),
  (4, 480, 540, 'anglais'),
  (4, 540, 600, 'histoire'),
  (4, 660 + 60, 660 + 120, 'svt'),
  (5, 480, 600, 'eps'),
  (5, 615, 675, 'svt'),
  (5, 675, 735, 'francais'),
];

/// Adds a complete invented school week to the shared demo: six subjects,
/// marks, attendance, chapters and fees for both children.
Map<String, dynamic> withSchoolWeek(Map<String, dynamic> seed) {
  List<dynamic> table(String name) =>
      seed.putIfAbsent(name, () => <dynamic>[]) as List;
  void add(String name, _Row row) =>
      table(name).add({'schoolId': _school, ...row});

  for (final s in _subjects) {
    add('subjects', {'id': 'demo-${s.key}', 'name': s.name});
    for (final (index, chapter) in s.chapters.indexed) {
      add('subject-matters', {
        'id': 'demo-${s.key}-matter-$index',
        'name': chapter,
        'subjectId': 'demo-${s.key}',
        'sequenceOrder': index + 1,
      });
    }
  }
  _classWeek(seed, add, 'a', ['demo-amina', 'demo-fatou', 'demo-yao']);
  _classWeek(seed, add, 'b', ['demo-youssef', 'demo-ines']);
  _fees(seed, add);
  return seed;
}

void _classWeek(
  _Row seed,
  void Function(String, _Row) add,
  String letter,
  List<String> pupils,
) {
  final group = 'demo-class-$letter';
  final child = pupils.first;
  for (final s in _subjects) {
    final offering = 'demo-${s.key}-$letter';
    add('class-subjects', {
      'id': offering,
      'subjectId': 'demo-${s.key}',
      'classGroupId': group,
      'academicYearId': _year,
      'coefficient': s.coefficient,
      'chapterCount': s.chapters.length,
      'completedChapterCount': s.done,
      'ongoingChapterCount': 1,
      'completedPercentage': ((s.done * 100 + s.ongoing) / s.chapters.length)
          .round(),
    });
    for (final index in Iterable<int>.generate(s.chapters.length)) {
      add('class-subject-matters', {
        'id': '$offering-matter-$index',
        'classSubjectId': offering,
        'subjectMatterId': 'demo-${s.key}-matter-$index',
        'status': index < s.done
            ? 'completed'
            : index == s.done
            ? 'in_progress'
            : 'planned',
        'completedPercentage': index < s.done
            ? 100
            : index == s.done
            ? s.ongoing
            : 0,
      });
    }
    for (final pupil in pupils) {
      add('subject-enrollments', {
        'id': '$pupil-${s.key}',
        'studentId': pupil,
        'academicYearId': _year,
        'classSubjectId': offering,
        'enrolledAt': '2026-09-01',
        'scope': 'year',
      });
    }
    for (final (index, (title, date, maximum, scores)) in s.marks.indexed) {
      final id = '$offering-mark-$index';
      add('assessments', {
        'id': id,
        'academicYearId': _year,
        'periodId': 'demo-t1',
        'teacherId': 'demo-teacher',
        'classSubjectId': offering,
        'classGroupId': group,
        'title': title,
        'maxScore': maximum,
        'coefficient': 1,
        'kind': 'quiz',
        'startsAt': '${date}T08:00:00Z',
        'endsAt': '${date}T09:00:00Z',
        'marksRevision': 0,
        'marksStatus': 'submitted',
      });
      for (final (place, pupil) in pupils.indexed) {
        add('assessment-results', {
          'id': '$id-$pupil',
          'studentId': pupil,
          'assessmentId': id,
          'score': scores[place],
          'maxScore': maximum,
          'designation': 'scored',
          'status': 'submitted',
        });
      }
    }
  }
  _lessons(seed, add, letter, group, child);
  _reports(seed, letter, pupils);
}

void _lessons(
  _Row seed,
  void Function(String, _Row) add,
  String letter,
  String group,
  String child,
) {
  final now = DateTime.utc(2026, 11, 10, 10, 15);
  final monday = DateTime.utc(2026, 10, 26);
  for (var week = 0; week < 4; week++) {
    for (final (weekday, from, to, key) in _week) {
      final day = monday.add(Duration(days: week * 7 + weekday - 1));
      final start = day.add(Duration(minutes: from));
      final end = day.add(Duration(minutes: to));
      final s = _subjects.firstWhere((row) => row.key == key);
      final id = 'demo-$key-$letter-$week-$weekday';
      final offering = 'demo-$key-$letter';
      final past = !end.isAfter(now);
      add('lesson-sessions', {
        'id': id,
        'academicYearId': _year,
        'classGroupId': group,
        'classSubjectId': offering,
        'teacherId': 'demo-teacher',
        'kind': 'lesson',
        'title': s.chapters[s.done],
        'subjectLabel': s.name,
        'displayLabel': s.name,
        'teacherName': s.teacher,
        'startsAt': start.toIso8601String(),
        'endsAt': end.toIso8601String(),
        'status': 'scheduled',
        if (past) 'sessionNote': 'Suite du chapitre et exercices en classe.',
        'progress': [
          if (past)
            {'matterId': '$offering-matter-${s.done}', 'completed': false},
        ],
      });
      if (!past) continue;
      add('class-subject-progress', {
        'id': '$id-progress',
        'lessonSessionId': id,
        'classSubjectMatterId': '$offering-matter-${s.done}',
        'completed': false,
      });
      final absent = day == DateTime.utc(2026, 10, 29) && letter == 'a';
      final late = day == DateTime.utc(2026, 11, 2) && from == 480;
      add('attendance', {
        'id': '$id-attendance',
        'studentId': child,
        'classGroupId': group,
        'academicYearId': _year,
        'lessonSessionId': id,
        'date': day.toIso8601String().substring(0, 10),
        'status': absent
            ? 'absent'
            : late
            ? 'late'
            : 'present',
        if (absent) 'reason': 'Rendez-vous médical',
        if (absent) 'justificationStatus': 'excused',
        'workflowVersion': 1,
      });
    }
  }
  // A dictation the family can prepare for.
  final id = 'demo-dictee-$letter';
  final slot = {
    'id': id,
    'academicYearId': _year,
    'classGroupId': group,
    'classSubjectId': 'demo-francais-$letter',
    'teacherId': 'demo-teacher',
    'title': 'Dictée préparée',
    'startsAt': '2026-11-12T10:00:00.000Z',
    'endsAt': '2026-11-12T11:00:00.000Z',
  };
  add('lesson-sessions', {
    ...slot,
    'kind': 'assessment',
    'subjectLabel': 'Français',
    'displayLabel': 'Dictée préparée',
    'teacherName': 'Koffi Yapi',
    'status': 'scheduled',
  });
  add('assessments', {
    ...slot,
    'periodId': 'demo-t1',
    'description': 'Relire le texte « Le lion et le rat ».',
    'maxScore': 20,
    'coefficient': 1,
    'kind': 'quiz',
    'marksRevision': 0,
    'marksStatus': 'draft',
  });
}

void _reports(_Row seed, String letter, List<String> pupils) {
  for (final report in (seed['results'] as List).cast<_Row>()) {
    final place = pupils.indexOf(report['studentId'] as String);
    if (place < 0 || report['academicYearId'] != _year) continue;
    final sections = (report['sectionResults'] as List).cast<_Row>();
    for (final s in _subjects) {
      num sum = 0;
      for (final (_, _, maximum, scores) in s.marks) {
        sum += 20 * scores[place] / maximum;
      }
      sections.add({
        'sectionKind': 'subject',
        'sectionId': 'subject:demo-${s.key}-$letter',
        'subjectId': 'demo-${s.key}',
        'classSubjectId': 'demo-${s.key}-$letter',
        'name': s.name,
        'coefficient': s.coefficient,
        'average': s.marks.isEmpty ? null : sum / s.marks.length,
      });
    }
    num total = 0, weights = 0;
    for (final row in sections.where((row) => row['average'] != null)) {
      total += (row['average'] as num) * (row['coefficient'] as num);
      weights += row['coefficient'] as num;
    }
    report['average'] = double.parse((total / weights).toStringAsFixed(2));
  }
}

void _fees(_Row seed, void Function(String, _Row) add) {
  const child = 'demo-amina';
  for (final (key, label, amount, paid, status, due) in const [
    ('cantine', 'Cantine de novembre', 15000, 0, 'overdue', '2026-11-05'),
    ('transport', 'Transport scolaire', 24000, 0, 'pending', '2026-12-05'),
    ('inscription', 'Inscription', 25000, 25000, 'paid', '2026-09-10'),
  ]) {
    add('student-charges', {
      'id': '$child-$key',
      'studentId': child,
      'academicYearId': _year,
      'label': label,
      'currency': 'XOF',
      'expectedAmount': amount,
      'allocatedAmount': paid,
      'adjustmentAmount': 0,
      'waiverAmount': 0,
      'status': status,
      'dueDate': due,
      'installments': <_Row>[],
    });
  }
  add('payments', {
    'id': '$child-receipt-inscription',
    'studentId': child,
    'academicYearId': _year,
    'accountId': '$child-account',
    'currency': 'XOF',
    'amount': 25000,
    'paymentDate': '2026-09-08',
    'method': 'mobile_money',
    'status': 'recorded',
    'reference': 'DEMO-000',
  });
  add('allocations', {
    'id': '$child-allocation-inscription',
    'accountId': '$child-account',
    'chargeId': '$child-inscription',
    'causedByPaymentId': '$child-receipt-inscription',
    'kind': 'settle',
    'amount': 25000,
  });
}
