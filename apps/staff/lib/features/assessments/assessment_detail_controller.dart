import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'assessment.dart';
import 'assessments_controller.dart';

class AssessmentDetailController extends LevitController {
  AssessmentDetailController(this.page, this.item);
  final AssessmentsController page;
  final Assessment item;
  bool get active => !isClosed && page.active && page.item == item;
  bool get manage => active && page.canEdit(item);
  bool get grade => active && page.canGrade(item);
  String get tab => page.tab;
  String? get mode => page.modal;
  bool get editing => manage && ['edit', 'attach'].contains(mode);
  bool get entry => grade && item.row['marksStatus'] == 'draft';
  final _saving = LxVar(false), _error = LxVar<String?>(null);
  bool get busy => _saving.value;
  String? get error => _error.value;
  void select(String key) {
    if (active && !busy) page.open(record: item.id, tab: key);
  }

  void back() {
    if (active && !busy) page.open();
  }

  void action([String? key]) {
    if (!active || busy) return;
    _error.value = null;
    if (key == 'grade-entry') {
      page.action(key, target: item.id, panel: 'entry');
      return;
    }
    page.action(key);
  }

  Future<void> confirm() async {
    final operation = mode;
    if (!manage || busy || !['delete', 'complete'].contains(operation)) return;
    _saving.value = true;
    _error.value = null;
    try {
      final api = page.work.client;
      final raw = await api.getAssessmentEditorContext({
        'classGroupId': page.group,
        'periodId': page.period!['id'],
      });
      if (!manage || mode != operation) return;
      final fresh = rows(
        raw['assessmentsRaw'],
      ).where((v) => v['id'] == item.id).firstOrNull;
      if (fresh == null || jsonEncode(fresh) != jsonEncode(item.row)) {
        _error.value = 'stale';
        return;
      }
      if (operation == 'delete') {
        await api.removeAssessment({'assessmentId': item.id});
      } else {
        await api.completeAssessment({'assessmentId': item.id});
      }
      if (!active) return;
      page.open(record: operation == 'delete' ? null : item.id);
      unawaited(page.refresh());
    } catch (_) {
      if (active) _error.value = 'save';
    } finally {
      if (!isClosed) _saving.value = false;
    }
  }
}
