part of 'mock_store.dart';

class MockSchool {
  const MockSchool({required this.id, required this.name, required this.years});

  final String id;
  final String name;
  final List<String> years;
}

class SchoolStudentGroup {
  const SchoolStudentGroup({required this.school, required this.students});

  final MockSchool school;
  final List<MockStudent> students;
}

class MockStudent {
  const MockStudent({
    required this.id,
    required this.schoolId,
    required this.firstName,
    required this.lastName,
  });

  final String id;
  final String schoolId;
  final String firstName;
  final String lastName;

  String get fullName => '$firstName $lastName';
  String get initials => '${firstName[0]}${lastName[0]}';
}

class MockSession {
  const MockSession({
    required this.id,
    required this.subject,
    required this.teacher,
    required this.category,
    required this.date,
    required this.startHour,
    required this.endHour,
    required this.dayIndex,
    this.logbookEntryId,
    this.assessmentDetailId,
    this.attendance = 'Présent',
    this.room = '',
  });

  final String id;
  final String subject;
  final String teacher;
  final HomeDayCategory category;
  final DateTime date;
  final int startHour;
  final int endHour;
  final int dayIndex;
  final String? logbookEntryId;
  final String? assessmentDetailId;
  final String attendance;
  final String room;
}

class MockAssessmentDetail {
  const MockAssessmentDetail({
    required this.id,
    required this.title,
    required this.description,
    required this.instructions,

    this.score,
    this.maxScore,
  });

  final String id;
  final String title;
  final String description;
  final String instructions;

  final double? score;
  final double? maxScore;
}

class MockEvent {
  const MockEvent({
    required this.title,
    required this.date,
    required this.description,
    this.endDate,
    this.kind = 'Événement',
    this.isNonSchoolDay = false,
  });

  final String title;
  final DateTime date;
  final DateTime? endDate;
  final String description;
  final String kind;
  final bool isNonSchoolDay;

  bool occursOn(DateTime day) {
    final start = DateTime(date.year, date.month, date.day);
    final endValue = endDate ?? date;
    final end = DateTime(endValue.year, endValue.month, endValue.day);
    final target = DateTime(day.year, day.month, day.day);
    return !target.isBefore(start) && !target.isAfter(end);
  }
}

class MockAttendance {
  const MockAttendance({
    required this.date,
    required this.subject,
    required this.status,
  });

  final DateTime date;
  final String subject;
  final String status;
}

class MockTopic {
  const MockTopic({
    required this.subject,
    required this.title,
    required this.progress,
  });

  final String subject;
  final String title;
  final double progress;
}

class MockAcademicPeriod {
  const MockAcademicPeriod({required this.id, required this.label});

  final String id;
  final String label;
}

class SubjectProgressSummary {
  const SubjectProgressSummary({
    required this.subject,
    required this.progress,
    required this.topicCount,
  });

  final String subject;
  final double progress;

  final int topicCount;
}

class MockLogbookEntry {
  const MockLogbookEntry({
    required this.id,
    required this.subject,
    required this.date,
    required this.chapter,
    required this.content,

    this.homework,
    this.objectives = const [],
  });

  final String id;
  final String subject;
  final DateTime date;
  final String chapter;
  final String content;

  final String? homework;
  final List<String> objectives;
}

class MockGrade {
  const MockGrade({
    required this.id,
    required this.subject,
    required this.title,
    required this.score,
    required this.maxScore,
    required this.period,
    required this.date,
    this.coefficient = 1,
  });

  final String id;
  final String subject;
  final String title;
  final double score;
  final double maxScore;
  final String period;
  final DateTime date;
  final double coefficient;
}

enum MockResultsPublicationState { draft, processed, published }

extension MockResultsPublicationStateLabels on MockResultsPublicationState {}

class MockSubjectPeriodResults {
  const MockSubjectPeriodResults({required this.subject, this.average});

  final String subject;

  final double? average;
}

class MockFeeLine {
  const MockFeeLine({
    required this.id,
    required this.label,
    required this.expected,
    required this.paid,
    required this.currency,
    required this.status,
    this.dueDate,

    this.description,
  });

  final String id;
  final String label;
  final double expected;
  final double paid;
  final String currency;
  final String status;
  final DateTime? dueDate;

  final String? description;

  double get balance => (expected - paid).clamp(0, expected);
}

class MockFeeInstallment {
  const MockFeeInstallment({
    required this.feeLineId,
    required this.label,
    required this.amount,
    required this.paid,
    required this.currency,
    required this.dueDate,
  });

  final String feeLineId;
  final String label;
  final double amount;
  final double paid;
  final String currency;
  final DateTime dueDate;

  double get balance => (amount - paid).clamp(0, amount);
}

class MockPayment {
  const MockPayment({
    required this.id,
    required this.feeLabel,
    required this.amount,
    required this.currency,
    required this.method,
    required this.date,
  });

  final String id;

  final String feeLabel;
  final double amount;
  final String currency;
  final String method;
  final DateTime date;
}

class MockMessage {
  MockMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.sentAt,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime sentAt;
  bool read;
}

enum HomeDayCategory { lesson, assessment }
