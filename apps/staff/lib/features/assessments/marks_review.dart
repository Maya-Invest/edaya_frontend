import '../../core/json.dart';

typedef GradeDraft = ({String score, String designation});
GradeDraft gradeDraft(Json? result) {
  final original = result?['originalEntry'];
  final score = original?['kind'] == 'numeric' ? original['value'] : result?['score'];
  return (designation: result?['designation'] ?? 'scored', score: score?.toString() ?? '');
}

class MarksReview {
  MarksReview(this.raw);
  final Json raw;
  Json get assessment => raw['assessment'];
  String get id => assessment['id'];
  String get status => assessment['marksStatus'];
  bool get draft => status == 'draft';
  int get revision => assessment['marksRevision'];
  int get gradingRevision => raw['gradingPolicy']?['revision'] ?? 0;
  bool get completed => raw['gradingPolicy']?['status'] == 'completed';
  List<Json> get students => rows(raw['students']);
  List<Json> get results => rows(raw['results']);
  List<Json> get corrections => rows(raw['corrections'] ?? []);
  List get published => raw['publishedResultIds'] ?? [];
  Json? result(String student) =>
      results.where((v) => v['studentId'] == student && v['assessmentId'] == id).firstOrNull;
  Json? conversion(Json? result) {
    final original = result?['originalEntry'];
    final calculation = result?['calculation'];
    if (original?['kind'] == 'numeric' &&
        original['value'] == calculation?['value'] &&
        original['maximum'] == calculation?['maximum']) {
      return null;
    }
    return calculation;
  }

  Json? correction(String? key) => corrections.where((v) => v['id'] == key).firstOrNull;
  bool allowed(String key) => raw['allowedActions']?[key] == true;
  bool editable(String student) =>
      draft &&
      completed &&
      students.any((s) => s['id'] == student) &&
      !published.contains(result(student)?['id']);
  bool correctable(String student) {
    final value = result(student);
    return value != null &&
        students.any((s) => s['id'] == student) &&
        allowed('requestCorrection') &&
        status == 'submitted' &&
        completed &&
        !published.contains(value['id']) &&
        !corrections.any((v) => v['status'] == 'pending');
  }

  Json? values(GradeDraft draft) {
    if (!completed) return null;
    if (draft.designation == 'absent' || draft.designation == 'exempt') {
      return {'designation': draft.designation, 'score': null};
    }
    final text = draft.score.trim();
    if (draft.designation != 'scored' || !RegExp(r'^(?:\d+(?:[.,]\d*)?|[.,]\d+)$').hasMatch(text)) {
      return null;
    }
    final score = num.tryParse(text.replaceAll(',', '.'));
    if (score == null || !score.isFinite || score < 0 || score > assessment['maxScore']) {
      return null;
    }
    return {'designation': 'scored', 'score': score};
  }

  Json get revisions => {
    'assessmentId': id,
    'expectedRevision': revision,
    'expectedGradingRevision': gradingRevision,
  };
}
