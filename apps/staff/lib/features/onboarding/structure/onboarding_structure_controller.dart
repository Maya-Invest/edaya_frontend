import 'package:edaya_staff/features/onboarding/data/dataset_catalog.dart';
import 'package:edaya_staff/features/onboarding/data/provision_inputs.dart';
import 'package:levit_flutter/levit_flutter.dart';

typedef _Structure = ({List<String> templates, Map<String, LevelInput> levels});

class OnboardingStructureController extends LevitController {
  OnboardingStructureController(
    this.catalog,
    List<String> templates,
    List<LevelInput> levels,
    this.onChanged,
    this.onContinue,
    this.onBack,
  ) {
    _draft = LxVar(
      _sync(templates.toSet(), {
        for (final level in levels) level.gradeLevelId: level,
      }),
      isSensitive: true,
    );
  }

  final DatasetCatalog catalog;
  final void Function(List<String>, List<LevelInput>) onChanged;
  final void Function() onContinue, onBack;
  late final LxVar<_Structure> _draft;
  static const maxClasses = 10;
  static const modes = ['numerical', 'alphabetical'];
  bool selected(DatasetTemplate template) =>
      _draft.value.templates.contains(template.id);
  LevelInput level(DatasetLevel grade) => _draft.value.levels[grade.id]!;
  Iterable<LevelInput> get _configured =>
      _draft.value.levels.values.where((level) => level.classCount > 0);
  int get levelCount => _configured.length;
  int get classCount =>
      _configured.fold(0, (count, level) => count + level.classCount);
  static bool valid(
    DatasetCatalog catalog,
    List<String> templates,
    List<LevelInput> levels,
  ) {
    if (templates.isEmpty || templates.toSet().length != templates.length) {
      return false;
    }
    final selected = catalog.templates
        .where((t) => templates.contains(t.id))
        .toList();
    if (selected.length != templates.length) return false;
    final permitted = selected
        .expand((t) => t.gradeLevels)
        .map((grade) => grade.id)
        .toSet();
    final seen = <String>{};
    var configured = false;
    for (final row in levels) {
      if (!seen.add(row.gradeLevelId) || row.classCount < 0) return false;
      if (row.classCount == 0) continue;
      if (!permitted.contains(row.gradeLevelId) ||
          row.capacity <= 0 ||
          !modes.contains(row.classNamingMode)) {
        return false;
      }
      configured = true;
    }
    return configured;
  }

  bool get ready => valid(
    catalog,
    _draft.value.templates,
    _draft.value.levels.values.toList(),
  );
  String preview(DatasetLevel grade) {
    final row = level(grade);
    final names = List.generate(
      row.classCount.clamp(0, maxClasses),
      (i) => grade.className(i, row.classNamingMode),
    );
    if (row.classCount > maxClasses) names.add('…');
    return names.join(', ');
  }

  // Use catalog order, retaining edits only for grades in the selected templates.
  _Structure _sync(Set<String> selected, Map<String, LevelInput> prior) {
    final templates = catalog.templates.where(
      (t) => selected.contains(t.id) && t.gradeLevels.isNotEmpty,
    );
    final levels = <String, LevelInput>{};
    for (final grade in templates.expand((t) => t.gradeLevels)) {
      final saved = prior[grade.id];
      levels[grade.id] = LevelInput(
        gradeLevelId: grade.id,
        classCount: saved == null || saved.classCount < 0
            ? 0
            : saved.classCount,
        capacity: saved?.capacity ?? 30,
        classNamingMode: saved?.classNamingMode ?? 'numerical',
      );
    }
    return (templates: [for (final t in templates) t.id], levels: levels);
  }

  void _publish() {
    final draft = _draft.value;
    onChanged(
      List.unmodifiable(draft.templates),
      List.unmodifiable(draft.levels.values),
    );
  }

  void toggle(DatasetTemplate template, bool? enabled) {
    if (enabled == null || template.gradeLevels.isEmpty) return;
    final draft = _draft.value;
    final ids = draft.templates.toSet();
    if (enabled) {
      ids.add(template.id);
    } else {
      ids.remove(template.id);
    }
    _draft.value = _sync(ids, draft.levels);
    _publish();
  }

  void _update(DatasetLevel grade, {int? count, int? capacity, String? mode}) {
    final draft = _draft.value;
    final current = draft.levels[grade.id];
    if (current == null) return;
    final row = LevelInput(
      gradeLevelId: grade.id,
      classCount: count ?? current.classCount,
      capacity: capacity ?? current.capacity,
      classNamingMode: mode ?? current.classNamingMode,
    );
    _draft.value = (
      templates: draft.templates,
      levels: {...draft.levels, grade.id: row},
    );
    _publish();
  }

  void adjust(DatasetLevel grade, int delta) => _update(
    grade,
    count: (level(grade).classCount + delta).clamp(0, maxClasses),
  );
  void setCapacity(DatasetLevel grade, String value) =>
      _update(grade, capacity: int.tryParse(value) ?? 0);
  void setMode(DatasetLevel grade, String mode) {
    if (modes.contains(mode)) _update(grade, mode: mode);
  }

  void next() {
    if (!ready) return;
    _publish();
    onContinue();
  }
}
