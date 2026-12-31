typedef _Row = Map<String, dynamic>;

const _school = 'demo-school', _year = 'demo-2026';

/// Pupils added to each class, as first and last names.
const _pupils = {
  'a': [
    ('Aya', 'Bamba'),
    ('Ibrahim', 'Cissé'),
    ('Mariam', 'Coulibaly'),
    ('Jean-Marc', 'Ehui'),
    ('Awa', 'Fofana'),
    ('Kévin', 'Gnahoré'),
    ('Salimata', 'Ouattara'),
    ('Christian', 'Tanoh'),
    ('Adjoua', 'Yapi'),
  ],
  'b': [
    ('Moussa', 'Bakayoko'),
    ('Grâce', 'Dago'),
    ('Souleymane', 'Konaté'),
    ('Prisca', 'N’Guessan'),
    ('Abdoul', 'Sanogo'),
    ('Esther', 'Zadi'),
  ],
  'c': [
    ('Emmanuel', 'Aka'),
    ('Fatoumata', 'Barry'),
    ('Didier', 'Djédjé'),
    ('Rokia', 'Kanté'),
    ('Ange', 'Kouamé'),
    ('Nadège', 'Lago'),
    ('Yacouba', 'Touré'),
    ('Ruth', 'Yao'),
  ],
};

/// Day of November 2026, start and end in minutes, class.
const _lessons = [
  (2, 480, 540, 'a'),
  (2, 615, 675, 'c'),
  (3, 480, 540, 'b'),
  (4, 540, 600, 'c'),
  (5, 660, 720, 'a'),
  (5, 840, 900, 'b'),
  (6, 480, 540, 'c'),
  (9, 840, 900, 'c'),
  (10, 480, 540, 'c'),
  (11, 480, 540, 'b'),
  (11, 615, 675, 'c'),
  (12, 480, 540, 'c'),
  (13, 480, 540, 'a'),
  (13, 540, 600, 'b'),
  (16, 540, 600, 'a'),
  (16, 660, 720, 'b'),
  (17, 480, 540, 'c'),
];

/// Lessons over but not written up, and one whose roll was forgotten.
const _unwritten = {'demo-c-9-840', 'demo-c-10-480', 'demo-b-5-840'};
const _uncalled = {'demo-c-9-840'};

const _chapters = {
  'a': [
    ('Nombres entiers', 'completed', 100),
    ('Les décimaux', 'planned', 0),
    ('Angles et triangles', 'planned', 0),
    ('Périmètres et aires', 'planned', 0),
  ],
  'b': [
    ('Nombres entiers', 'completed', 100),
    ('Les décimaux', 'in_progress', 50),
    ('Angles et triangles', 'planned', 0),
    ('Périmètres et aires', 'planned', 0),
  ],
  'c': [
    ('Nombres relatifs', 'completed', 100),
    ('Expressions littérales', 'completed', 100),
    ('Symétrie centrale', 'in_progress', 50),
    ('Proportionnalité', 'planned', 0),
    ('Statistiques', 'planned', 0),
  ],
};

/// Gives the shared demo teacher a third class and a believable fortnight:
/// full classes, lessons that do not overlap, work left to finish.
_Row withTeachingWeek(_Row seed) {
  List<dynamic> table(String name) =>
      seed.putIfAbsent(name, () => <dynamic>[]) as List;
  void add(String name, _Row row) =>
      table(name).add({'schoolId': _school, 'academicYearId': _year, ...row});

  add('class-groups', {
    'id': 'demo-class-c',
    'name': '5e A',
    'attendanceMode': 'session',
    'gradeLevelId': 'demo-level',
  });
  add('class-subjects', {
    'id': 'demo-math-c',
    'subjectId': 'demo-math',
    'classGroupId': 'demo-class-c',
    'coefficient': 3,
  });
  add('teacher-assignments', {
    'id': 'demo-math-c-assignment',
    'teacherId': 'demo-teacher',
    'kind': 'subject',
    'status': 'active',
    'classGroupId': 'demo-class-c',
    'classSubjectId': 'demo-math-c',
  });
  final classes = <String, List<String>>{
    'a': ['demo-amina', 'demo-fatou', 'demo-yao'],
    'b': ['demo-youssef', 'demo-ines'],
    'c': [],
  };
  for (final MapEntry(key: letter, value: pupils) in _pupils.entries) {
    for (final (index, (first, last)) in pupils.indexed) {
      final id = 'demo-$letter-pupil-$index';
      classes[letter]!.add(id);
      add('students', {
        'id': id,
        'firstName': first,
        'lastName': last,
        'identifier': 'ED-${letter.toUpperCase()}$index',
        'status': 'active',
      });
      add('enrollments', {
        'id': '$id-enrollment',
        'studentId': id,
        'classGroupId': 'demo-class-$letter',
        'status': 'active',
        'enrolledAt': '2026-09-01',
      });
      add('subject-enrollments', {
        'id': '$id-math',
        'studentId': id,
        'classSubjectId': 'demo-math-$letter',
        'enrolledAt': '2026-09-01',
        'scope': 'year',
      });
    }
  }
  _separateLessons(seed);
  _programme(seed, add);
  _addLessons(add, classes);
  _marks(add, classes);
  _reports(add, classes['b']!.skip(2));
  _messages(add);
  return seed;
}

/// The shared demo gives both classes the same hours: a family sees one.
void _separateLessons(_Row seed) {
  const hours = {
    'demo-math-b-lesson-0': ('2026-11-09T11:00', '2026-11-09T12:00'),
    'demo-math-b-lesson-1': ('2026-11-10T11:15', '2026-11-10T12:15'),
    'demo-math-b-lesson-2': ('2026-11-10T14:15', '2026-11-10T15:15'),
    'demo-math-b-lesson-3': ('2026-11-12T14:00', '2026-11-12T15:00'),
  };
  for (final lesson in (seed['lesson-sessions'] as List).cast<_Row>()) {
    if (hours[lesson['id']] case (final start, final end)) {
      lesson['startsAt'] = '$start:00.000Z';
      lesson['endsAt'] = '$end:00.000Z';
    }
  }
}

void _programme(_Row seed, void Function(String, _Row) add) {
  (seed['subject-matters'] as List).cast<_Row>().single['sequenceOrder'] = 2;
  for (final MapEntry(key: letter, value: chapters) in _chapters.entries) {
    for (final (index, (name, status, percent)) in chapters.indexed) {
      final matter = 'demo-math-$letter-matter-$index';
      add('subject-matters', {
        'id': matter,
        'name': name,
        'subjectId': 'demo-math',
        'sequenceOrder': letter == 'c' || index == 0 ? index + 1 : index + 2,
      });
      add('class-subject-matters', {
        'id': 'demo-math-$letter-chapter-$index',
        'classSubjectId': 'demo-math-$letter',
        'subjectMatterId': matter,
        'status': status,
        'completedPercentage': percent,
      });
    }
  }
  for (final offering in (seed['class-subjects'] as List).cast<_Row>()) {
    final chapters = (seed['class-subject-matters'] as List)
        .cast<_Row>()
        .where((row) => row['classSubjectId'] == offering['id'])
        .toList();
    if (chapters.isEmpty) continue;
    int count(String status) =>
        chapters.where((row) => row['status'] == status).length;
    final total = chapters.fold<int>(
      0,
      (sum, row) => sum + (row['completedPercentage'] as int),
    );
    offering.addAll({
      'chapterCount': chapters.length,
      'completedChapterCount': count('completed'),
      'ongoingChapterCount': count('in_progress'),
      'completedPercentage': (total / chapters.length).round(),
    });
  }
}

void _addLessons(
  void Function(String, _Row) add,
  Map<String, List<String>> classes,
) {
  final now = DateTime.utc(2026, 11, 10, 10, 15);
  for (final (day, from, to, letter) in _lessons) {
    final id = 'demo-$letter-$day-$from';
    final start = DateTime.utc(2026, 11, day, 0, from);
    final end = DateTime.utc(2026, 11, day, 0, to);
    final past = !end.isAfter(now);
    final title = letter == 'c'
        ? 'Symétrie centrale'
        : 'Fractions et proportions';
    add('lesson-sessions', {
      'id': id,
      'classGroupId': 'demo-class-$letter',
      'classSubjectId': 'demo-math-$letter',
      'teacherId': 'demo-teacher',
      'kind': 'lesson',
      'title': title,
      'subjectLabel': 'Mathématiques',
      'displayLabel': title,
      'teacherName': 'Aminata Traoré',
      'startsAt': start.toIso8601String(),
      'endsAt': end.toIso8601String(),
      'status': 'scheduled',
      'sessionNote': past && !_unwritten.contains(id)
          ? 'Exercices corrigés au tableau.'
          : null,
    });
    if (!past || letter == 'b' || _uncalled.contains(id)) continue;
    for (final (index, pupil) in classes[letter]!.indexed) {
      add('attendance', {
        'id': '$id-$pupil',
        'studentId': pupil,
        'classGroupId': 'demo-class-$letter',
        'lessonSessionId': id,
        'date': start.toIso8601String().substring(0, 10),
        'status': (index + day) % 9 == 0 ? 'absent' : 'present',
        'workflowVersion': 1,
      });
    }
  }
}

void _marks(
  void Function(String, _Row) add,
  Map<String, List<String>> classes,
) {
  void sheet(
    String id,
    String letter,
    String title,
    String date,
    String kind, {
    required bool submitted,
    required int marked,
    int maximum = 20,
  }) {
    add('assessments', {
      'id': id,
      'periodId': 'demo-t1',
      'teacherId': 'demo-teacher',
      'classSubjectId': 'demo-math-$letter',
      'classGroupId': 'demo-class-$letter',
      'title': title,
      'maxScore': maximum,
      'coefficient': 1,
      'kind': kind,
      'startsAt': '${date}T08:00:00Z',
      'endsAt': '${date}T09:00:00Z',
      'marksRevision': 0,
      'marksStatus': submitted ? 'submitted' : 'draft',
    });
    for (final (index, pupil) in classes[letter]!.take(marked).indexed) {
      add('assessment-results', {
        'id': '$id-$pupil',
        'studentId': pupil,
        'assessmentId': id,
        'score': (maximum * (.45 + (index * 7 % 11) / 20)).roundToDouble(),
        'maxScore': maximum,
        'designation': 'scored',
        'status': submitted ? 'submitted' : 'draft',
      });
    }
  }

  sheet(
    'demo-a-entiers',
    'a',
    'Nombres entiers',
    '2026-10-08',
    'exam',
    submitted: true,
    marked: 12,
  );
  sheet(
    'demo-c-relatifs',
    'c',
    'Nombres relatifs',
    '2026-10-15',
    'exam',
    submitted: true,
    marked: 8,
  );
  sheet(
    'demo-c-symetrie',
    'c',
    'Symétrie centrale',
    '2026-11-06',
    'quiz',
    submitted: false,
    marked: 5,
  );
  for (final (index, pupil) in classes['a']!.skip(3).indexed) {
    add('assessment-results', {
      'id': 'demo-math-a-submitted-$pupil',
      'studentId': pupil,
      'assessmentId': 'demo-math-a-submitted',
      'score': 9 + index % 8,
      'maxScore': 20,
      'designation': 'scored',
      'status': 'submitted',
    });
  }
  for (final (index, pupil) in classes['b']!.skip(2).indexed) {
    add('assessment-results', {
      'id': 'demo-math-b-submitted-$pupil',
      'studentId': pupil,
      'assessmentId': 'demo-math-b-submitted',
      'score': 10 + index,
      'maxScore': 20,
      'designation': 'scored',
      'status': 'submitted',
    });
  }
}

/// Reports of the titulaire's class that still wait for a comment.
void _reports(void Function(String, _Row) add, Iterable<String> pupils) {
  for (final (index, pupil) in pupils.indexed) {
    final average = 10 + index;
    add('results', {
      'id': '$pupil-report-$_year',
      'studentId': pupil,
      'classGroupId': 'demo-class-b',
      'periodId': 'demo-t1',
      'average': average,
      'sectionResults': [
        {
          'sectionKind': 'subject',
          'sectionId': 'subject:demo-math-b',
          'subjectId': 'demo-math',
          'classSubjectId': 'demo-math-b',
          'name': 'Mathématiques',
          'coefficient': 2,
          'average': average,
          'comment': index.isEven ? 'Des progrès réguliers.' : null,
        },
      ],
      'version': 1,
      'status': 'draft',
      'teacherComment': index.isEven ? 'Un trimestre sérieux.' : null,
      'generatedAt': '2026-11-10T10:15:00.000Z',
    });
  }
}

void _messages(void Function(String, _Row) add) {
  const id = 'demo-thread-b';
  add('conversations', {
    'id': id,
    'assignmentIds': ['demo-math-b-assignment', 'demo-titulaire'],
    'destination': 'teacher',
    'studentId': 'demo-youssef',
    'studentName': 'Youssef Koné',
    'classGroupId': 'demo-class-b',
    'schoolName': 'Collège Lumière d’Abidjan',
    'guardianName': 'Moussa Koné',
    'guardianId': 'demo-guardian',
    'teacherId': 'demo-teacher',
    'teacherName': 'Aminata Traoré',
    'subject': 'Absence de vendredi',
    'version': 1,
    'updatedAt': '2026-11-09T17:20:00.000Z',
    'allowedActions': {'reply': true},
    'lastMessage': 'Youssef a rendez-vous chez le dentiste vendredi matin.',
    'unread': false,
  });
  add('messages', {
    'id': '$id-1',
    'conversationId': id,
    'authorKind': 'guardian',
    'authorName': 'Moussa Koné',
    'authorId': 'demo-guardian',
    'sequence': 1,
    'body': 'Youssef a rendez-vous chez le dentiste vendredi matin.',
    'createdAt': '2026-11-09T17:20:00.000Z',
  });
}
