import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';

/// Active class identity, with the same grade and subject boundaries as Rust.
class ClassContext {
  ClassContext(this.work, this.id, this.grade, this.name);
  final Workspace work;
  final String id, grade, name;
  static Future<ClassContext> load(Workspace work, String id) async {
    final classes = await work.client.classGroups.listAll({
      'schoolId': work.schoolId,
      'academicYearId': work.yearId,
      'id': id,
    });
    final row = classes
        .where(
          (r) =>
              r['id'] == id &&
              r['schoolId'] == work.schoolId &&
              r['academicYearId'] == work.yearId,
        )
        .firstOrNull;
    if (row == null || work.yearId == null) throw ApiError(404, null);
    return ClassContext(work, id, row['gradeLevelId'], row['name']);
  }

  bool allows(
    String permission, {
    String? subject,
    bool anySubject = false,
  }) => work
      .scopes(permission)
      .any(
        (scope) => switch (scope) {
          SchoolGrantScope() => true,
          GradeLevelGrantScope(:final gradeLevelId) => gradeLevelId == grade,
          ClassGroupGrantScope(:final classGroupId) => classGroupId == id,
          SubjectGrantScope(
            :final gradeLevelId,
            :final classGroupId,
            :final subjectId,
          ) =>
            (subject != null || anySubject) &&
                gradeLevelId == grade &&
                (classGroupId == null || classGroupId == id) &&
                (subjectId == null || subject == subjectId || anySubject),
          AllGrantScope(:final grain) =>
            grain == GrantGrain.gradeLevel ||
                grain == GrantGrain.classGroup ||
                grain == GrantGrain.subject && (subject != null || anySubject),
          _ => false,
        },
      );
}

const _catalog = {
  'Allemand': 'German',
  'Anglais': 'English',
  'Arts Plastiques': 'Visual arts',
  'Éducation aux Droits de l’Homme et à la Citoyenneté':
      'Human rights and citizenship education',
  "Éducation aux Droits de l'Homme et à la Citoyenneté":
      'Human rights and citizenship education',
  'Éducation Physique et Sportive': 'Physical education',
  'Espagnol': 'Spanish',
  'Français': 'French',
  'Histoire-Géographie': 'History and geography',
  'Mathématiques': 'Mathematics',
  'Éducation Musicale': 'Music',
  'Physique-Chimie': 'Physics and chemistry',
  'Philosophie': 'Philosophy',
  'Sciences de la Vie et de la Terre': 'Life and earth sciences',
  'Technologie': 'Technology',
  'TICE': 'ICT',
  'Scientifique': 'Science',
  'Littéraire': 'Literature',
  'Langues': 'Languages',
  'Sciences humaines': 'Humanities',
};

String catalogLabel(String raw, String language) => language == 'en'
    ? _catalog[raw.trim()] ?? raw
    : _catalog.entries.where((e) => e.value == raw.trim()).firstOrNull?.key ??
          raw;
