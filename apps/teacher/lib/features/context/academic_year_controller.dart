import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../auth/session_storage.dart';

class AcademicYearController extends LevitController
    with LevitReactiveTasksMixin {
  AcademicYearController({
    required SessionStorage sessionStorage,
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
  }) : _sessionStorage = sessionStorage,
       _session = session,
       _schoolClient = schoolClient;

  final SessionStorage _sessionStorage;
  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;

  final _years = LxVar<List<Map<String, dynamic>>>(const []);
  late final years = _years.asReadable;
  final _selectedYearId = LxVar<String?>(null);
  late final selectedYearId = _selectedYearId.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  String? get selectedYearLabel {
    final yearId = selectedYearId.value;
    if (yearId == null) {
      return null;
    }
    for (final year in years.value) {
      if (year['id'] == yearId) {
        return year['name'] as String? ?? yearId;
      }
    }
    return yearId;
  }

  List<String> get yearLabels => years.value
      .map((year) => year['name'] as String? ?? year['id'] as String)
      .toList();

  String? idForYearLabel(String label) {
    for (final year in years.value) {
      final name = year['name'] as String? ?? year['id'] as String;
      if (name == label) {
        return year['id'] as String?;
      }
    }
    return null;
  }

  int _generation = 0;
  bool confirmedNoPublishedYear = false;

  void clearSelection() {
    _generation++;
    confirmedNoPublishedYear = false;
    _years.value = const [];
    _selectedYearId.value = null;
    _errorMessage.value = '';
  }

  Future<void> loadYears() async {
    final generation = ++_generation;
    confirmedNoPublishedYear = false;
    if (!_session.hasSchoolSession) {
      _years.value = const [];
      _selectedYearId.value = null;
      return;
    }

    _errorMessage.value = '';
    await runLatestOrNull('loadYears', (task) async {
      try {
        final rows = await _schoolClient().academicYears.listAll();
        task.throwIfCancelled();
        if (isClosed || generation != _generation) return;
        final sorted = rows.toList(growable: true)
          ..sort((a, b) {
            final aName = a['name'] as String? ?? '';
            final bName = b['name'] as String? ?? '';
            return bName.compareTo(aName);
          });
        if (sorted.isEmpty) {
          confirmedNoPublishedYear = true;
          _selectedYearId.value = null;
          _errorMessage.value = systemL10n().noAcademicYearsAvailable;
          _years.value = const [];
          return;
        }
        await _applyYearSelection(sorted);
        task.throwIfCancelled();
      } on api.ApiError catch (error) {
        if (isClosed || generation != _generation) return;
        _selectedYearId.value = null;
        _errorMessage.value = systemL10n().couldNotLoadAcademicYears('$error');
        _years.value = const [];
      } on Object catch (error) {
        if (isClosed || generation != _generation) return;
        _selectedYearId.value = null;
        _errorMessage.value = systemL10n().couldNotLoadAcademicYears('$error');
        _years.value = const [];
      }
    });
  }

  Future<void> selectYear(String yearId) async {
    _selectedYearId.value = yearId;
    await _sessionStorage.writeAcademicYearId(yearId);
  }

  Future<void> _applyYearSelection(
    List<Map<String, dynamic>> sortedYears,
  ) async {
    _years.value = sortedYears;

    // Teacher work follows the school's published year, never a saved year
    // from another school or a future draft chosen by alphabetical order.
    final activeYear = publishedTeacherYear(sortedYears);
    _selectedYearId.value = activeYear?['id'] as String?;
    if (activeYear == null) {
      confirmedNoPublishedYear = true;
      _errorMessage.value = systemL10n().thisSchoolHasNoPublishedSchoolYear;
    }
  }
}

Map<String, dynamic>? publishedTeacherYear(List<Map<String, dynamic>> years) =>
    years.where((year) => year['status'] == 'published').firstOrNull;
