import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';
import '../auth/session_storage.dart';

class AcademicYearController extends LevitController with LevitTasksMixin {
  AcademicYearController({
    this.archive = false,
    this.initialYearId,
    required SessionStorage sessionStorage,
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
  }) : _sessionStorage = sessionStorage,
       _session = session,
       _schoolClient = schoolClient;

  final bool archive;
  final String? initialYearId;
  final SessionStorage _sessionStorage;
  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;

  final _years = LxVar<List<Map<String, dynamic>>>(const []);
  late final years = _years.asReadable;
  final _yearsBySchool = LxVar<Map<String, List<Map<String, dynamic>>>>(
    const {},
  );
  late final yearsBySchool = _yearsBySchool.asReadable;
  final _selectedYearId = LxVar<String?>(null);
  late final selectedYearId = _selectedYearId.asReadable;
  final _selectedYearBySchool = LxVar<Map<String, String>>(const {});
  late final selectedYearBySchool = _selectedYearBySchool.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  String? get selectedYearLabel {
    return yearLabelFor(selectedYearId.value);
  }

  String? selectedYearLabelForSchool(String schoolId) {
    final yearId = selectedYearBySchool.value[schoolId] ?? selectedYearId.value;
    return yearLabelFor(yearId, schoolId: schoolId);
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

  int _loadGeneration = 0;
  void applyGuardianChoices(List<Map<String, dynamic>> rows, String? selected) {
    ++_loadGeneration;
    final sorted = _sortYears(rows);
    _years.value = sorted;
    _indexYearsBySchool(sorted);
    _errorMessage.value = '';
    _selectedYearId.value = selected;
  }

  Future<bool> loadYears() async {
    final generation = ++_loadGeneration;
    final school = _session.schoolIdHeader;
    bool current() =>
        !isClosed &&
        generation == _loadGeneration &&
        school == _session.schoolIdHeader;
    if (!_session.isAuthenticated || !_session.hasSchoolSession) {
      _years.value = const [];
      _yearsBySchool.value = const {};
      _selectedYearId.value = null;
      return false;
    }
    var loaded = false;
    _errorMessage.value = '';
    await runLatestOrNull('loadYears', (task) async {
      try {
        final rows = await _schoolClient()
            .cancelledBy(task.cancelled)
            .academicYears
            .listAll();
        task.throwIfCancelled();
        if (!current()) return;
        if (rows.isEmpty) {
          _years.value = const [];
          _yearsBySchool.value = const {};
          _selectedYearId.value = null;
          _errorMessage.value = systemL10n().noAcademicYearsAvailable;
          loaded = true;
          return;
        }
        await _applyYearSelection(_sortYears(rows));
        task.throwIfCancelled();
        loaded = true;
      } catch (error) {
        task.throwIfCancelled();
        if (!current()) return;
        _years.value = const [];
        _yearsBySchool.value = const {};
        _selectedYearId.value = null;
        _errorMessage.value = systemL10n().couldNotLoadAcademicYears(
          error.toString(),
        );
      }
    }, metadata: personalTask);
    return loaded && current();
  }

  Future<void> selectYear(String yearId) async {
    _selectedYearId.value = yearId;
    if (archive) return;
    final schoolId = _session.schoolIdHeader;
    if (schoolId != null && schoolId.isNotEmpty) {
      _selectedYearBySchool.value = {
        ...selectedYearBySchool.value,
        schoolId: yearId,
      };
      await _sessionStorage.writeAcademicYearIdForSchool(schoolId, yearId);
      return;
    }
    await _sessionStorage.writeAcademicYearId(yearId);
  }

  Future<void> selectYearForSchool(String schoolId, String yearId) async {
    if (schoolId.isEmpty) {
      await selectYear(yearId);
      return;
    }
    _selectedYearBySchool.value = {
      ...selectedYearBySchool.value,
      schoolId: yearId,
    };
    await _sessionStorage.writeAcademicYearIdForSchool(schoolId, yearId);
    final currentSchool = _session.schoolIdHeader;
    if (currentSchool == null ||
        currentSchool.isEmpty ||
        currentSchool == schoolId) {
      _selectedYearId.value = yearId;
    }
  }

  Future<void> applyStoredYearForSchool(String schoolId) async {
    if (!archive || schoolId.isEmpty) return;
    final stored = await _sessionStorage.readAcademicYearIdForSchool(schoolId);
    if (stored == null || stored == selectedYearId.value) return;
    if (!yearsForSchool(schoolId).any((year) => year['id'] == stored) &&
        !years.value.any((year) => year['id'] == stored)) {
      return;
    }
    await selectYearForSchool(schoolId, stored);
  }

  Future<void> _applyYearSelection(
    List<Map<String, dynamic>> sortedYears,
  ) async {
    _years.value = sortedYears;
    _indexYearsBySchool(sortedYears);

    final requested = archive ? initialYearId : null;
    final selected =
        sortedYears.where((y) => y['id'] == requested).firstOrNull ??
        sortedYears.where((y) => y['status'] == 'published').firstOrNull;
    _selectedYearId.value = selected?['id'] as String?;
    if (selected == null)
      _errorMessage.value = systemL10n().noPublishedSchoolYear;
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
