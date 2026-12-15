import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_service.dart';

const subjectPath = '/configuration/structure/subjects';
const categoriesKind = ReferenceCatalogKind.subjectCategories;
const disciplinesKind = ReferenceCatalogKind.academicDisciplines;

const _subjectLabels = {
  'Allemand': 'German',
  'Anglais': 'English',
  'Arts Plastiques': 'Visual arts',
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
};
String canonicalSubject(String name) =>
    _subjectLabels.entries.where((e) => e.value == name).firstOrNull?.key ??
    name;

// Some imported catalogs use the stable category slug before a school has
// created its own editable labels. Prefer the school's label when available.
String? importedCategory(String id) =>
    switch (id.split(':subject-category:').last.toLowerCase()) {
      'scientific' || 'scientifique' => 'Scientifique',
      'literary' || 'litteraire' => 'Littéraire',
      'languages' || 'langues' => 'Langues',
      'humanities' || 'sciences-humaines' => 'Sciences humaines',
      'sport' => 'Sport',
      'arts' => 'Arts',
      _ => null,
    };

class SubjectChapter {
  SubjectChapter(Json r)
    : id = r['id'],
      subject = r['subjectId'],
      name = r['name'],
      shortName = r['shortName'] ?? r['name'],
      description = r['description'] ?? '',
      order = r['sequenceOrder'],
      weight = r['progressWeight'] ?? 1,
      hours = r['estimatedHours'];
  final String id, subject, name, shortName, description;
  final num order, weight;
  final num? hours;
}

class CatalogSubject {
  CatalogSubject(Json r, this.chapters)
    : id = r['id'],
      name = r['name'],
      shortName = r['shortName'] ?? r['name'],
      categoryId = r['categoryId'],
      categoryName = r['categoryName'],
      color = r['color'] ?? 'mint',
      optional = r['isOptional'] == true,
      moduleId = r['reportModuleId'],
      order = r['reportOrder'] ?? 0,
      coefficient = r['coefficient'],
      disciplineId = r['disciplineId'],
      weekly = r['periodsPerWeek'],
      minSpan = r['minPeriodSpan'],
      maxSpan = r['maxPeriodSpan'];
  final String id, name, shortName, categoryId, color;
  final bool optional;
  final String? categoryName, moduleId, disciplineId;
  final int order;
  final int? weekly, minSpan, maxSpan;
  final num? coefficient;
  final List<SubjectChapter> chapters;
  String get english => _subjectLabels[name] ?? name;
  String get summary => [
    chapters.take(3).map((e) => e.name).join(' · '),
    if (chapters.length > 3) '(+${chapters.length - 3})',
  ].join(' ');
  static int compare(CatalogSubject a, CatalogSubject b) {
    final index = a.order.compareTo(b.order);
    if (index != 0) return index;
    final title = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return title == 0 ? a.id.compareTo(b.id) : title;
  }
}

class ReportModule {
  ReportModule(Json r)
    : id = r['id'],
      name = r['name'],
      shortName = r['shortName'] ?? r['name'],
      order = r['order'],
      weight = r['weightingMode'] == 'explicit' ? r['explicitWeight'] : null;
  final String id, name, shortName;
  final int order;
  final num? weight;
  static int compare(ReportModule a, ReportModule b) =>
      a.order == b.order ? a.id.compareTo(b.id) : a.order.compareTo(b.order);
}

class ModuleGroup {
  ModuleGroup(this.module, this.members, this.visible);
  final ReportModule? module;
  final List<CatalogSubject> members, visible;
  num? get total => members.any((s) => s.coefficient == null)
      ? null
      : members.fold<num>(0, (total, s) => total + s.coefficient!);
}

class SubjectCatalog {
  SubjectCatalog(
    this.revision,
    this.threshold,
    this.modules,
    this.subjects,
    this.categories,
  );
  final int revision;
  final num? threshold;
  final List<ReportModule> modules;
  final List<CatalogSubject> subjects;
  final List<CatalogEntry> categories;
  ReportModule? module(String? id) =>
      modules.where((m) => m.id == id).firstOrNull;
  CatalogSubject? subject(String? id) =>
      subjects.where((s) => s.id == id).firstOrNull;
  CatalogEntry? category(String? id) =>
      categories.where((s) => s.id == id).firstOrNull;
  CatalogEntry? label(CatalogSubject s) {
    final name = s.categoryName ?? importedCategory(s.categoryId);
    return category(s.categoryId) ??
        (name == null || name.isEmpty
            ? null
            : CatalogEntry(s.categoryId, name, '', false));
  }

  List<CatalogSubject> members(String? id) =>
      subjects.where((s) => s.moduleId == id).toList();

  List<ModuleGroup> groups(String query, String? filter) {
    final term = query.trim().toLowerCase();
    bool matches(CatalogSubject s) {
      if (filter != null && s.categoryId != filter) return false;
      final text = [
        s.name,
        s.english,
        s.shortName,
        label(s)?.name ?? '',
        s.summary,
      ].join(' ');
      return text.toLowerCase().contains(term);
    }

    final result = <ModuleGroup>[];
    for (final module in <ReportModule?>[...modules, null]) {
      final all = members(module?.id);
      final subset = all.where(matches).toList();
      if (subset.isNotEmpty || term.isEmpty && filter == null) {
        result.add(ModuleGroup(module, all, subset));
      }
    }
    return result;
  }

  List<Json> move(String id, String? destination, {String? before}) {
    final dragged = subject(id);
    if (dragged == null ||
        before == id ||
        destination != null && module(destination) == null) {
      return [];
    }
    final list = members(destination)..remove(dragged);
    final i = before == null
        ? list.length
        : list.indexWhere((m) => m.id == before);
    if (i < 0) return [];
    list.insert(i, dragged);
    final source = dragged.moduleId;
    List<Json> assign(List<CatalogSubject> rows, String? moduleId) => [
      for (final (index, item) in rows.indexed)
        {'subjectId': item.id, 'moduleId': moduleId, 'order': index + 1},
    ];
    return [
      ...assign(list, destination),
      if (source != destination)
        ...assign(members(source)..remove(dragged), source),
    ];
  }
}
