import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';

class AcademicYearController extends LevitController with LevitTasksMixin {
  AcademicYearController({required AppSessionController session})
    : _session = session;

  final AppSessionController _session;

  final _years = LxVar<List<Map<String, dynamic>>>(const []);
  late final years = _years.asReadable;
  final _yearsBySchool = LxVar<Map<String, List<Map<String, dynamic>>>>(
    const {},
  );
  late final yearsBySchool = _yearsBySchool.asReadable;
  final _selectedYearId = LxVar<String?>(null);
  late final selectedYearId = _selectedYearId.asReadable;

  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  String? get selectedYearLabel {
    return yearLabelFor(selectedYearId.value);
  }

  List<Map<String, dynamic>> yearsForSchool(String schoolId) {
    if (schoolId.isNotEmpty) {
      final scoped = yearsBySchool.value[schoolId];
      if (scoped != null && scoped.isNotEmpty) return scoped;
    }
    return years.value;
  }

  String? yearLabelFor(String? yearId, {String? schoolId}) {
    if (yearId == null) return null;
    final pool = schoolId == null ? years.value : yearsForSchool(schoolId);
    for (final year in pool) {
      if (year['id'] == yearId) {
        return year['name'] as String? ?? yearId;
      }
    }
    if (schoolId != null) {
      for (final year in years.value) {
        if (year['id'] == yearId) {
          return year['name'] as String? ?? yearId;
        }
      }
    }
    return yearId;
  }

  void applyGuardianChoices(List<Map<String, dynamic>> rows, String? selected) {
    final sorted = _sortYears(rows);
    _years.value = sorted;
    _indexYearsBySchool(sorted);
    _errorMessage.value = '';
    _selectedYearId.value = selected;
  }

  void _indexYearsBySchool(List<Map<String, dynamic>> rows) {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final schoolId = row['schoolId'] as String? ?? '';
      if (schoolId.isEmpty) continue;
      map.putIfAbsent(schoolId, () => []).add(row);
    }
    final current = _session.schoolIdHeader;
    if (map.isEmpty && current != null && current.isNotEmpty) {
      map[current] = List<Map<String, dynamic>>.from(rows);
    }
    _yearsBySchool.value = map;
  }

  List<Map<String, dynamic>> _sortYears(List<Map<String, dynamic>> rows) {
    final sortedYears = rows.toList(growable: true)
      ..sort((a, b) {
        final aName = a['name'] as String? ?? '';
        final bName = b['name'] as String? ?? '';
        return bName.compareTo(aName);
      });
    return sortedYears;
  }
}
