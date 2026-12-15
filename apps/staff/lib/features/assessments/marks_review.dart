import 'package:edaya_staff/common/models/record.dart';

typedef GradeDraft = ({String score, String designation});
GradeDraft gradeDraft(Json? result) {
  final original = result?['originalEntry'];
  final score = original?['kind'] == 'numeric'
      ? original['value']
      : result?['score'];
  return (
    designation: result?['designation'] ?? 'scored',
    score: score?.toString() ?? '',
  );
}

bool _same(Object? a, Object? b) {
  if (a is List && b is List) {
    return a.length == b.length &&
        a.asMap().entries.every((e) => _same(e.value, b[e.key]));
  }
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _same(a[key], b[key]));
  }
  return a == b;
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
  Json? result(String student) => results
      .where((v) => v['studentId'] == student && v['assessmentId'] == id)
      .firstOrNull;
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

  Json? correction(String? key) =>
      corrections.where((v) => v['id'] == key).firstOrNull;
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
    if (draft.designation != 'scored' ||
        !RegExp(r'^(?:\d+(?:[.,]\d*)?|[.,]\d+)$').hasMatch(text)) {
      return null;
    }
    final score = num.tryParse(text.replaceAll(',', '.'));
    if (score == null ||
        !score.isFinite ||
        score < 0 ||
        score > assessment['maxScore']) {
      return null;
    }
    return {'designation': 'scored', 'score': score};
  }

  Json get revisions => {
    'assessmentId': id,
    'expectedRevision': revision,
    'expectedGradingRevision': gradingRevision,
  };
  Json payload(String student, GradeDraft draft) => {
    ...revisions,
    'studentId': student,
    'id': result(student)?['id'] ?? 'ar-$id-$student',
    ...values(draft)!,
  };
  Json _context(String student) => {
    'assessment': Map.of(assessment)
      ..remove('marksRevision')
      ..remove('marksReview'),
    'policy': raw['gradingPolicy'],
    'published': [...published]..sort(),
    'corrections': corrections,
    'students': students.map((v) => v['id']).toList()..sort(),
    'results': results.where((r) => r['studentId'] != student).toList()
      ..sort((a, b) => a['id'].compareTo(b['id'])),
  };

  /// A single successful write advances exactly one revision. A different
  /// roster, policy, correction or peer's mark invalidates remaining drafts.
  bool follows(MarksReview before, Json saved) {
    final student = saved['studentId'];
    final current = result(student);
    return current != null &&
        revision == before.revision + 1 &&
        _same(_context(student), before._context(student)) &&
        const [
          'id',
          'revision',
          'score',
          'designation',
        ].every((k) => current[k] == saved[k]);
  }
}
