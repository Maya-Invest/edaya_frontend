import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';

class LevelPolicy {
  LevelPolicy(Json row)
    : yearId = row['academicYearId'],
      revision = row['revision'],
      status = row['status'],
      scale = GradeScale(row['scale']);
  final String yearId, status;
  final int revision;
  final GradeScale scale;
}

class GradeLevel {
  GradeLevel(Json row)
    : id = row['id'],
      schoolId = row['schoolId'],
      name = row['name'],
      shortName = row['shortName'] ?? row['name'],
      cycle = row['cycle'] ?? '',
      order = row['order'],
      policies =
          rows(row['gradingPolicies'] ?? const []).map(LevelPolicy.new).toList()
            ..sort((a, b) => b.revision.compareTo(a.revision)) {
    if (id.isEmpty ||
        schoolId.isEmpty ||
        policies.any((p) => p.scale.schoolId != schoolId)) {
      throw const FormatException('Invalid grade level');
    }
  }

  final String id, schoolId, name, shortName, cycle;
  final int order;
  final List<LevelPolicy> policies;
  LevelPolicy? policy(String? yearId) =>
      policies.where((p) => p.yearId == yearId).firstOrNull;

  static int compare(GradeLevel a, GradeLevel b) {
    final order = a.order.compareTo(b.order);
    return order != 0
        ? order
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}

typedef LevelCatalog = ({List<GradeLevel> levels, List<Json> classes});
