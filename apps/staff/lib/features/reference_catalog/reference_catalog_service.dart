import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';

enum ReferenceCatalogKind {
  academicDisciplines(
    'R044',
    'Disciplines académiques',
    'Academic disciplines',
  ),
  placementStatuses('R047', 'Statuts d’affectation', 'Placement statuses'),
  staffRoles('R048', 'Rôles du personnel', 'Staff roles'),
  subjectCategories('R049', 'Catégories de matières', 'Subject categories');

  const ReferenceCatalogKind(this.id, this.fr, this.en);
  final String id, fr, en;
  bool get categories => this == subjectCategories;
  String title(StaffLabels labels) => labels.t(fr, en);

  bool _school(Workspace work, String key) =>
      work.scopes(key).whereType<SchoolGrantScope>().isNotEmpty;

  bool canManage(Workspace work) =>
      canRead(work) &&
      (_school(work, 'ACADEMIC_CATALOG_MANAGE') ||
          this == staffRoles && _school(work, 'STAFF_MANAGE'));

  // Rust requires a separate read grant for categories. The inherited Svelte
  // settings menu can still be visible to a manager without that grant.
  bool canRead(Workspace work) =>
      WorkspaceNavigation.catalogs(work.can).contains(id) &&
      (_school(work, 'ACADEMIC_CATALOG_READ') ||
          (!categories && _school(work, 'ACADEMIC_CATALOG_MANAGE')) ||
          (this == staffRoles &&
              (_school(work, 'STAFF_READ') || _school(work, 'STAFF_MANAGE'))));
}

class CatalogEntry {
  const CatalogEntry(this.id, this.name, this.shortName, this.active);
  final String id, name, shortName;
  final bool active;
  bool get distinct => shortName.isNotEmpty && shortName != name;

  String label(ReferenceCatalogKind kind, StaffLabels labels) {
    if (!kind.categories) return name;
    return switch (name.trim()) {
      'Scientifique' || 'Science' => labels.t('Scientifique', 'Science'),
      'Littéraire' || 'Literature' => labels.t('Littéraire', 'Literature'),
      'Langues' || 'Languages' => labels.t('Langues', 'Languages'),
      'Sciences humaines' ||
      'Humanities' => labels.t('Sciences humaines', 'Humanities'),
      _ => name,
    };
  }
}

class ReferenceCatalogService {
  ReferenceCatalogService(this.work, this.kind);
  final Workspace work;
  final ReferenceCatalogKind kind;
  EntityResource get _resource => switch (kind) {
    ReferenceCatalogKind.academicDisciplines => work.client.academicDisciplines,
    ReferenceCatalogKind.placementStatuses => work.client.placementStatuses,
    ReferenceCatalogKind.staffRoles => work.client.staffRoles,
    ReferenceCatalogKind.subjectCategories => work.client.subjectCategories,
  };

  Future<List<CatalogEntry>> load() async {
    final rows = await _resource.listAll({'schoolId': work.schoolId});
    final seen = <String>{};
    final entries = <CatalogEntry>[];
    for (final row in rows) {
      final id = row['id'];
      if (row['schoolId'] != work.schoolId ||
          id is! String ||
          id.isEmpty ||
          !seen.add(id)) {
        throw const FormatException('Invalid catalog entry');
      }
      entries.add(
        CatalogEntry(
          id,
          row['name'],
          row['shortName'] ?? '',
          kind.categories || row['isActive'] == true,
        ),
      );
    }
    if (kind.categories) {
      entries.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }
    return List.unmodifiable(entries);
  }

  Future<Json> delete(String id) => _resource.delete(id: id);
  Future<Json> save(CatalogEntry entry) {
    final payload = <String, dynamic>{
      'id': entry.id,
      'name': entry.name,
      if (entry.shortName.isNotEmpty) 'shortName': entry.shortName,
      if (!kind.categories) 'isActive': entry.active,
    };
    return switch (kind) {
      ReferenceCatalogKind.academicDisciplines =>
        work.client.configureAcademicDiscipline(payload),
      ReferenceCatalogKind.placementStatuses =>
        work.client.configurePlacementStatus(payload),
      ReferenceCatalogKind.staffRoles => work.client.configureStaffRole(
        payload,
      ),
      ReferenceCatalogKind.subjectCategories =>
        work.client.configureSubjectCategory(payload),
    };
  }
}
