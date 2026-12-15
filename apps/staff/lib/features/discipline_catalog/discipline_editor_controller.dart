import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'discipline_catalog_controller.dart';

enum TaskFailure { forbidden, invalid, unavailable }

class DisciplineEditorController extends LevitController with LevitTasksMixin {
  DisciplineEditorController(this.page, this.target, this.confirm);
  final DisciplineCatalogController page;
  final TaskTarget target;
  final Future<bool> Function(BuildContext) confirm;
  bool get deleting => target.task == DisciplineTask.delete;
  bool get creating => target.task == DisciplineTask.create;
  bool get current =>
      !isClosed &&
      !isClosing &&
      page.here &&
      page.manage &&
      page.target == target;
  late final String _id = target.item?['id'] ?? 'disc-${newUuid()}';
  static const keys = [
    'name',
    'shortName',
    'severity',
    'defaultDurationDays',
    'description',
  ];
  late final _initial = {
    for (final key in keys) key: target.item?[key]?.toString() ?? '',
  };
  late final _initialKind = MeasureKind.values.byName(
    target.item?['kind'] ?? 'sanction',
  );
  late final _kind = own(LxVar(_initialKind));
  MeasureKind get kind => _kind.value;
  final fields = <String, TextEditingController>{};
  final nodes = <String, FocusNode>{};
  final _saving = LxVar(false);
  final _failure = LxVar<TaskFailure?>(null);
  final _invalid = LxVar(<String>{});
  bool invalid(String key) => _invalid.value.contains(key);
  bool get saving => _saving.value;
  TaskFailure? get failure => _failure.value;
  bool _committed = false;
  String _suggestion = '';
  bool get dirty =>
      !deleting &&
      (kind != _initialKind ||
          keys.any((key) => fields[key]!.text != _initial[key]));
  late final focus = own(
    FocusScopeNode(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop),
  );

  @override
  void onInit() {
    super.onInit();
    if (!deleting) {
      for (final key in keys) {
        fields[key] = own(TextEditingController(text: _initial[key]));
        nodes[key] = own(FocusNode());
      }
    }
    own(page.shell.router.guardExit(_guard));
    own(page.restoreFocus);
  }

  Future<bool> _guard(Uri next) async {
    if (_committed || !current) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = page
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && current && !saving;
  }

  void close() {
    if (!saving && current) page.dismiss();
  }

  void choose(MeasureKind next) {
    if (!saving) _kind.value = next;
  }

  void changed(String key) {
    _failure.value = null;
    if (invalid(key)) _invalid.value = {..._invalid.value}..remove(key);
    if (!creating || key != 'name') return;
    final short = fields['shortName']!;
    if (short.text.isEmpty || short.text == _suggestion) {
      short.text = _suggestion = suggestShortName(fields[key]!.text);
      if (invalid('shortName')) {
        _invalid.value = {..._invalid.value}..remove('shortName');
      }
    }
  }

  Future<void> submit() async {
    if (!current || saving || _committed) return;
    final values = {for (final e in fields.entries) e.key: e.value.text.trim()};
    final payload = <String, dynamic>{'id': _id};
    if (!deleting) {
      final problems = <String>{};
      if (values['name']!.isEmpty) problems.add('name');
      final short = values['shortName']!;
      if (short.isEmpty || short.characters.length > 32) {
        problems.add('shortName');
      }
      for (final key in ['severity', 'defaultDurationDays']) {
        final raw = values[key]!;
        final value = int.tryParse(raw, radix: 10);
        if (raw.isNotEmpty &&
            (value == null || value <= 0 || value > 4294967295)) {
          problems.add(key);
        }
        payload[key] = value;
      }
      _invalid.value = problems;
      if (problems.isNotEmpty) {
        nodes[problems.first]?.requestFocus();
        return;
      }
      payload.addAll({
        'name': values['name'],
        'kind': kind.name,
        'shortName': short,
        'description': values['description']!.isEmpty
            ? null
            : values['description'],
      });
    }
    _saving.value = true;
    _failure.value = null;
    await runJoin<void>('commit', (task) async {
      try {
        final api = page.work.client;
        final response = deleting
            ? await api.removeDisciplinaryAction({'disciplinaryActionId': _id})
            : await api.configureDisciplinaryAction(payload);
        if (task.isCancelled || !current) return;
        if (!deleting &&
            (response['id'] != _id ||
                response['schoolId'] != page.work.schoolId)) {
          throw const FormatException('Wrong action');
        }
        _committed = true;
        page.committed();
      } catch (error) {
        if (task.isCancelled || !current) return;
        _failure.value = switch (error) {
          ApiError(status: 403 || 409) => TaskFailure.forbidden,
          ApiError(status: 400 || 422) => TaskFailure.invalid,
          _ => TaskFailure.unavailable,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(page.session.restore());
        }
      } finally {
        if (!isClosed && !isClosing) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
