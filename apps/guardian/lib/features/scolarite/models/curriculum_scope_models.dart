class CurriculumClassSubjectOption {
  const CurriculumClassSubjectOption({
    required this.id,
    required this.subjectName,
    required this.classLabel,
    required this.offering,
  });

  final String id;

  final String subjectName;
  final Map<String, dynamic> offering;
  final String classLabel;

  String get label => '$classLabel · $subjectName';
}

enum CurriculumMatterStatus {
  notStarted,
  inProgress,
  completed;

  static CurriculumMatterStatus fromApi(String? value) {
    return switch (value) {
      'completed' => CurriculumMatterStatus.completed,
      'in_progress' => CurriculumMatterStatus.inProgress,
      _ => CurriculumMatterStatus.notStarted,
    };
  }
}

class CurriculumMatterProgress {
  const CurriculumMatterProgress({
    required this.name,
    required this.sequenceOrder,
    required this.status,
    required this.completedPercentage,
  });

  final String name;
  final int sequenceOrder;
  final CurriculumMatterStatus status;
  final int completedPercentage;
}

class CurriculumProgressOverview {
  const CurriculumProgressOverview({
    required this.classSubjectCompletedPercentage,
    this.chapterCount = 0,
    this.completedChapterCount = 0,
    this.ongoingChapterCount = 0,
    required this.matters,
  });

  factory CurriculumProgressOverview.fromOffering(
    Map<String, dynamic> row, {
    List<CurriculumMatterProgress> matters = const [],
  }) => CurriculumProgressOverview(
    chapterCount: (row['chapterCount'] as num?)?.toInt() ?? matters.length,
    ongoingChapterCount: (row['ongoingChapterCount'] as num?)?.toInt() ?? 0,
    completedChapterCount: (row['completedChapterCount'] as num?)?.toInt() ?? 0,
    classSubjectCompletedPercentage:
        (row['completedPercentage'] as num?)?.toInt() ?? 0,
    matters: matters,
  );

  final int classSubjectCompletedPercentage;
  final int chapterCount, completedChapterCount, ongoingChapterCount;
  final List<CurriculumMatterProgress> matters;
}

class CurriculumLogMatterSnapshot {
  const CurriculumLogMatterSnapshot({
    required this.matterName,
    required this.completed,
    this.notes,
  });

  final String matterName;
  final bool? completed;
  final String? notes;
}

class CurriculumLogEntry {
  const CurriculumLogEntry({
    required this.displayLabel,
    required this.startsAt,

    this.sessionNote,
    this.matterSnapshots = const [],
  });

  final String displayLabel;

  final DateTime startsAt;

  final String? sessionNote;
  final List<CurriculumLogMatterSnapshot> matterSnapshots;

  bool get hasContent =>
      (sessionNote != null && sessionNote!.trim().isNotEmpty) ||
      matterSnapshots.isNotEmpty;
}
