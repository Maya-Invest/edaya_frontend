import 'dart:math';

import 'package:edaya_api_client/edaya_api_client.dart' as api;

List<Map<String, dynamic>> unwrapFamilyFeedbackList(dynamic result) {
  if (result is List) {
    return result.whereType<Map<String, dynamic>>().toList();
  }
  if (result is Map<String, dynamic>) {
    final items = result['items'];
    if (items is List) {
      return items.whereType<Map<String, dynamic>>().toList();
    }
  }
  return const [];
}

String familyFeedbackRequestId() {
  final random = Random.secure();
  return 'ff-${DateTime.now().toUtc().microsecondsSinceEpoch}-${random.nextInt(1 << 32)}';
}

class FamilyFeedbackContext {
  const FamilyFeedbackContext({
    required this.studentName,
    required this.teacherName,
    required this.subjectName,
    required this.className,
    required this.periodName,
  });

  factory FamilyFeedbackContext.fromJson(Map<String, dynamic> json) {
    return FamilyFeedbackContext(
      studentName: json['studentName'] as String? ?? '',
      teacherName: json['teacherName'] as String? ?? '',
      subjectName: json['subjectName'] as String? ?? '',
      className: json['className'] as String? ?? '',
      periodName: json['periodName'] as String? ?? '',
    );
  }

  final String studentName;
  final String teacherName;
  final String subjectName;
  final String className;
  final String periodName;

  String get summary {
    return [
      studentName,
      teacherName,
      subjectName,
      className,
      periodName,
    ].where((value) => value.isNotEmpty).join(' · ');
  }
}

class GuardianFeedbackTarget {
  GuardianFeedbackTarget.fromJson(Map<String, dynamic> json)
    : id = json['targetId'] as String,
      studentId = json['studentId'] as String,
      state = json['slotState'] as String,
      context = FamilyFeedbackContext.fromJson(json);
  final String id, studentId, state;
  final FamilyFeedbackContext context;
}

class GuardianFamilyFeedbackCampaign {
  GuardianFamilyFeedbackCampaign.fromJson(Map<String, dynamic> json)
    : campaignId = json['campaignId'] as String,
      title = json['title'] as String,
      completed = json['completedTargets'] as int,
      total = json['totalTargets'] as int,
      targets = (json['targets'] as List)
          .cast<Map<String, dynamic>>()
          .map(GuardianFeedbackTarget.fromJson)
          .toList();
  final String campaignId, title;
  final int completed, total;
  final List<GuardianFeedbackTarget> targets;
  bool get hasOpenTargets => targets.any((t) => t.state == 'open');
}

class FamilyFeedbackInstrumentItem {
  const FamilyFeedbackInstrumentItem({
    required this.id,
    this.description,
    required this.stem,
  });

  factory FamilyFeedbackInstrumentItem.fromJson(Map<String, dynamic> json) {
    return FamilyFeedbackInstrumentItem(
      id: json['id'] as String? ?? '',
      description: json['description'] as String?,
      stem: json['label'] as String? ?? '',
    );
  }

  final String id;
  final String stem;
  final String? description;
}

class FamilyFeedbackInstrument {
  const FamilyFeedbackInstrument({
    required this.allowComment,
    required this.intro,
    required this.confidentialityNotice,
    required this.scaleHelper,
    required this.scaleLabels,
    required this.commentPrompt,
    required this.items,
  });

  factory FamilyFeedbackInstrument.fromJson(Map<String, dynamic> json) {
    return FamilyFeedbackInstrument(
      allowComment: json['allowComment'] == true,
      intro: [
        json['templateTitle'],
        json['templateDescription'],
      ].whereType<String>().join('\n'),
      confidentialityNotice: json['confidentialityNotice'] as String? ?? '',
      scaleHelper: json['scaleHelper'] as String? ?? '',
      scaleLabels: {
        for (final entry in (json['scaleLabels'] as Map? ?? const {}).entries)
          entry.key.toString(): entry.value.toString(),
      },
      commentPrompt: json['commentPrompt'] as String? ?? '',
      items: [
        for (final item in json['questions'] as List? ?? const [])
          if (item is Map<String, dynamic>)
            FamilyFeedbackInstrumentItem.fromJson(item),
      ],
    );
  }

  final bool allowComment;
  final String intro;
  final String confidentialityNotice;
  final String scaleHelper;
  final Map<String, String> scaleLabels;
  final String commentPrompt;
  final List<FamilyFeedbackInstrumentItem> items;
}

class GuardianFamilyFeedbackQuestionnaire {
  const GuardianFamilyFeedbackQuestionnaire({
    required this.campaignId,
    required this.studentId,
    required this.slotId,
    required this.slotState,
    this.closesAt,
    this.context,
    this.instrument,
    this.completedAt,
  });

  factory GuardianFamilyFeedbackQuestionnaire.fromJson(
    Map<String, dynamic> json,
  ) {
    final receipt = json['receipt'];
    final context = json['context'];
    return GuardianFamilyFeedbackQuestionnaire(
      campaignId: json['campaignId'] as String? ?? '',
      studentId: json['studentId'] as String? ?? '',
      slotId: json['slotId'] as String? ?? '',
      slotState: json['slotState'] as String? ?? '',
      closesAt: json['closesAt'] as String?,
      context: context is Map<String, dynamic>
          ? FamilyFeedbackContext.fromJson(context)
          : null,
      instrument: FamilyFeedbackInstrument.fromJson({
        ...json,
        ...?json['copy'] as Map<String, dynamic>?,
      }),
      completedAt: receipt is Map<String, dynamic>
          ? receipt['completedAt'] as String?
          : null,
    );
  }

  final String campaignId;
  final String studentId;
  final String slotId;
  final String slotState;
  final String? closesAt;
  final FamilyFeedbackContext? context;
  final FamilyFeedbackInstrument? instrument;
  final String? completedAt;

  bool get isOpen => slotState == 'open';
  bool get isCompleted => slotState == 'completed';
  bool get isAlreadyCompleted => slotState == 'already_completed';
}

class FamilyFeedbackQuestionAggregate {
  const FamilyFeedbackQuestionAggregate({
    required this.questionId,
    required this.label,
    required this.suppressed,
    required this.nScored,
    required this.nCannotAssess,
    required this.distribution,
  });

  factory FamilyFeedbackQuestionAggregate.fromJson(Map<String, dynamic> json) {
    final raw = json['distribution'] as Map<String, dynamic>? ?? const {};
    return FamilyFeedbackQuestionAggregate(
      label: json['questionLabel'] as String,
      questionId: json['questionId'] as String? ?? '',
      suppressed: json['suppressed'] as bool? ?? true,
      nScored: json['nScored'] as int? ?? 0,
      nCannotAssess: json['nCannotAssess'] as int? ?? 0,
      distribution: {
        1: raw['1'] as int? ?? 0,
        2: raw['2'] as int? ?? 0,
        3: raw['3'] as int? ?? 0,
        4: raw['4'] as int? ?? 0,
        5: raw['5'] as int? ?? 0,
      },
    );
  }

  final String questionId, label;
  final bool suppressed;
  final int nScored;
  final int nCannotAssess;
  final Map<int, int> distribution;
}

class TeacherFamilyFeedbackResult {
  const TeacherFamilyFeedbackResult({
    required this.campaignId,
    required this.targetId,
    required this.title,
    required this.className,
    required this.subjectName,
    required this.eligibleSlotCount,
    required this.completedSlotCount,
    required this.responseRate,
    required this.overallSuppressed,
    required this.questions,
    this.themes,
    this.classGroupId,
    this.classSubjectId,
    this.academicYearId,
    this.academicPeriodId,
  });

  factory TeacherFamilyFeedbackResult.fromJson(Map<String, dynamic> json) {
    return TeacherFamilyFeedbackResult(
      targetId: json['targetId'] as String,
      title: json['campaignTitle'] as String,
      className: json['className'] as String,
      subjectName: json['subjectName'] as String,
      campaignId: json['campaignId'] as String? ?? '',
      classGroupId: json['classGroupId'] as String?,
      classSubjectId: json['classSubjectId'] as String?,
      academicYearId: json['academicYearId'] as String?,
      academicPeriodId: json['academicPeriodId'] as String?,
      eligibleSlotCount: json['eligibleSlotCount'] as int? ?? 0,
      completedSlotCount: json['completedSlotCount'] as int? ?? 0,
      responseRate: (json['responseRate'] as num?)?.toDouble() ?? 0,
      overallSuppressed: json['overallSuppressed'] as bool? ?? true,
      questions: [
        for (final item in json['questions'] as List? ?? const [])
          if (item is Map<String, dynamic>)
            FamilyFeedbackQuestionAggregate.fromJson(item),
      ],
      themes: json['themes'] as String?,
    );
  }

  final String campaignId, targetId, title, className, subjectName;
  final String? classGroupId, classSubjectId, academicYearId, academicPeriodId;
  final int eligibleSlotCount;
  final int completedSlotCount;
  final double responseRate;
  final bool overallSuppressed;
  final List<FamilyFeedbackQuestionAggregate> questions;
  final String? themes;
}

/// Loads one pupil's visible campaigns, or the guardian's family list when no pupil is selected.
Future<List<GuardianFamilyFeedbackCampaign>>
listGuardianFamilyFeedbackCampaigns(
  api.SchoolClient client, {
  required String studentId,
}) async {
  final result = await client.getGuardianFeedbackCampaigns({
    'studentId': studentId,
  });
  return unwrapFamilyFeedbackList(
    result,
  ).map(GuardianFamilyFeedbackCampaign.fromJson).toList();
}

Future<GuardianFamilyFeedbackQuestionnaire>
getGuardianFamilyFeedbackQuestionnaire(
  api.SchoolClient client, {
  required String campaignId,
  required String studentId,
  required String targetId,
  required String locale,
}) async {
  final result = await client
      .runQuery('get-guardian-family-feedback-questionnaire', {
        'campaignId': campaignId,
        'studentId': studentId,
        'targetId': targetId,
        'locale': locale == 'en' ? 'en' : 'fr',
      });
  return GuardianFamilyFeedbackQuestionnaire.fromJson(result);
}

enum FamilyFeedbackReceipt { recorded, alreadyCompleted }

Future<FamilyFeedbackReceipt> submitFamilyFeedbackResponse(
  api.SchoolClient client, {
  required String campaignId,
  required String studentId,
  required String targetId,
  required String requestId,
  required Map<String, Object> answers,
  String? comment,
}) async {
  final receipt = await client.runCommand('submit-family-feedback-response', {
    'requestId': requestId,
    'campaignId': campaignId,
    'studentId': studentId,
    'targetId': targetId,
    'answers': answers,
    if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
  });
  return (receipt['alreadyCompleted'] as bool)
      ? FamilyFeedbackReceipt.alreadyCompleted
      : FamilyFeedbackReceipt.recorded;
}

Future<List<TeacherFamilyFeedbackResult>> listTeacherFeedbackSummaries(
  api.SchoolClient client, {
  String? classGroupId,
  String? classSubjectId,
  String? academicYearId,
}) async {
  final result = await client.getTeacherFeedbackSummaries({
    if (classGroupId != null) 'classGroupId': classGroupId,
    if (classSubjectId != null) 'classSubjectId': classSubjectId,
    if (academicYearId != null) 'academicYearId': academicYearId,
  });
  return unwrapFamilyFeedbackList(
    result,
  ).map(TeacherFamilyFeedbackResult.fromJson).toList();
}

Future<TeacherFamilyFeedbackResult> getTeacherFamilyFeedbackResult(
  api.SchoolClient client,
  String targetId,
) async {
  final result = await client.runQuery('get-teacher-family-feedback-result', {
    'targetId': targetId,
  });
  return TeacherFamilyFeedbackResult.fromJson(result);
}
