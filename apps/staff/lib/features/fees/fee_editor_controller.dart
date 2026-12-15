import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'fee.dart';
import 'fees_controller.dart';

enum FeeIssue { denied, invalid, conflict, uncertain }

class FeeEditorController extends ReadController<BillingOptions> {
  FeeEditorController(this.page, this.target, this.confirm)
    : super(page.session, page.work);
  final FeesController page;
  final FeeTarget target;
  final Future<bool> Function(BuildContext) confirm;
  Fee? get fee => target.fee;
  bool get creating => target.action == FeeAction.create;
  bool get form => creating || target.action == FeeAction.edit;
  bool get active => current && page.active && page.request == target;
  late final money = fee?.currency ?? page.service.currency;
  late final _id = fee?.id ?? newUuid();
  String _request = newUuid();
  late final Map<String, String> _initial;
  final _draft = LxVar(<String, String>{}, isSensitive: true);
  final _parts = LxVar(<int>[], isSensitive: true);
  final _busy = LxVar(false);
  final _issue = LxVar<FeeIssue?>(null);
  final fields = <String, TextEditingController>{};
  late final _grades = own(
    LxVar(_initialAudience('gradeLevelIds'), isSensitive: true),
  );
  late final _placements = own(
    LxVar(_initialAudience('placementStatusIds'), isSensitive: true),
  );
  Set<String>? _initialAudience(String key) =>
      (fee?.automatic[key] as List?)?.cast<String>().toSet();
  Set<String>? audience(bool grade) =>
      grade ? _grades.value : _placements.value;
  bool _saved = false;
  int _next = 0;
  bool get busy => _busy.value;
  bool get locked => busy || issue == FeeIssue.uncertain;
  FeeIssue? get issue => _issue.value;
  String value(String key) => _draft.value[key]?.trim() ?? '';
  List<int> get parts => _parts.value;
  String get mode => value('mode');
  bool get autoAllowed => page.service.canAutomate && data?.allowed == true;
  bool get hasAuto => mode != 'off' || (fee?.mode ?? 'off') != 'off';
  bool get dirty =>
      form &&
      (!mapEquals(_initial, _draft.value) ||
          !setEquals(_grades.value, _initialAudience('gradeLevelIds')) ||
          !setEquals(
            _placements.value,
            _initialAudience('placementStatusIds'),
          ));
  @override
  bool get canLoad => form || hasAuto;
  @override
  Future<BillingOptions> read(LevitTaskContext task) => page.service.options();
  @override
  void onInit() {
    final record = fee;
    _initial = {
      'name': record?.name ?? '',
      'shortName': record?.shortName ?? '',
      'description': record?.description ?? '',
      'price': record == null ? '' : money.input(record.price),
      'category': record?.category ?? 'tuition',
      'mode': record?.mode ?? 'off',
      'dueDate': record?.dueDate ?? '',
    };
    for (final row in record?.installments ?? <Json>[]) {
      final key = _next++;
      _initial.addAll({
        'label$key': row['label'],
        'percentage$key': row['percentage'].toString().replaceFirst(
          RegExp(r'\.0$'),
          '',
        ),
        'dueDate$key': Fee.day(row['dueDate']),
      });
    }
    _parts.value = List.generate(_next, (i) => i);
    _draft.value = {..._initial};
    for (final key in _initial.keys) {
      if (key != 'mode' && key != 'category') {
        fields[key] = own(TextEditingController(text: _initial[key]));
      }
    }
    super.onInit();
    own(page.shell.router.guardExit(_exit));
  }

  Future<bool> _exit(Uri next) async {
    if (!active || _saved) return true;
    if (busy) return false;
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
    return context != null && await confirm(context) && active && !busy;
  }

  void cancel() {
    if (active && !busy) page.close();
  }

  void _changed() {
    _issue.value = null;
    _request = newUuid();
  }

  void change(String key, String value) {
    if (locked) return;
    final values = {..._draft.value, key: value};
    if (creating &&
        key == 'name' &&
        values['shortName'] == suggestShortName(this.value('name'))) {
      fields['shortName']!.text = values['shortName'] = suggestShortName(value);
    }
    _draft.value = values;
    _changed();
  }

  void select(bool grade, Set<String>? ids) {
    if (locked || !autoAllowed) return;
    (grade ? _grades : _placements).value = ids;
    _changed();
  }

  void toggle(bool grade, String id, bool add) {
    final ids = {...?audience(grade)};
    if (add) {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    select(grade, ids);
  }

  void addPart() {
    if (locked) return;
    final i = _next++;
    final draft = {..._draft.value};
    for (final name in ['label', 'percentage', 'dueDate']) {
      final key = '$name$i';
      final value = name == 'percentage' && parts.isEmpty ? '100' : '';
      draft[key] = value;
      fields[key] = own(TextEditingController(text: value));
    }
    _draft.value = draft;
    _parts.value = [...parts, i];
    _changed();
  }

  void removePart(int i) {
    if (locked) return;
    final draft = {..._draft.value};
    for (final key in ['label$i', 'percentage$i', 'dueDate$i']) {
      draft.remove(key);
    }
    _draft.value = draft;
    _parts.value = [...parts]..remove(i);
    _changed();
  }

  bool validDate(String key) =>
      value(key).isEmpty || SchoolDates.civil(value(key)) != null;
  String? date(String key) => value(key).isEmpty ? null : value(key);
  double? percent(int i) {
    final input = value('percentage$i').replaceAll(',', '.');
    if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(input)) return null;
    final n = double.tryParse(input);
    return n != null && n >= 0.01 && n <= 100 ? n : null;
  }

  double get total => parts.fold<double>(0, (n, i) => n + (percent(i) ?? 0));
  bool get balanced => parts.isEmpty || (total - 100).abs() < 1e-9;
  bool get validAmount =>
      money.supported &&
      money.currency == page.service.currency.currency &&
      (money.parse(value('price')) ?? 0) > 0;
  bool validSelection(bool grade) {
    final selected = audience(grade);
    if (selected == null) return true;
    final choices = grade ? data?.grades : data?.placements;
    return selected.isNotEmpty &&
        choices != null &&
        selected.every(choices.containsKey);
  }

  bool get valid =>
      !form ||
      value('name').isNotEmpty &&
          value('shortName').isNotEmpty &&
          value('shortName').characters.length <= 32 &&
          validAmount &&
          categories.contains(value('category')) &&
          billingModes.contains(mode) &&
          validDate('dueDate') &&
          balanced &&
          parts.every(
            (i) =>
                value('label$i').isNotEmpty &&
                percent(i) != null &&
                validDate('dueDate$i'),
          ) &&
          (mode != 'matching' || validSelection(true) && validSelection(false));
  bool get ready =>
      active &&
      !busy &&
      (!_saved) &&
      (!hasAuto || autoAllowed) &&
      (!form || dirty && valid);
  Json payload() => {
    'id': _id,
    if (creating) ...{
      'academicYearId': work.yearId,
      'currency': money.currency,
      'status': 'active',
    } else
      'requestId': _request,
    if (form) ...{
      'name': value('name'),
      'shortName': value('shortName'),
      'category': value('category'),
      'description': value('description').isEmpty ? null : value('description'),
      'defaultPrice': money.parse(value('price')),
      'billingTerms': {
        'kind': 'one_time',
        'singleDueDate': date('dueDate'),
        'installments': [
          for (final i in parts)
            {
              'label': value('label$i'),
              'percentage': percent(i),
              'dueDate': date('dueDate$i'),
            },
        ],
      },
      if (hasAuto)
        'autoBilling': {
          'mode': mode,
          if (mode == 'matching') ...{
            'gradeLevelIds': _grades.value?.toList(),
            'placementStatusIds': _placements.value?.toList(),
          },
        },
    },
  };
  Future<void> save() async {
    if (!ready) return;
    await runJoin<void>('fee-write', (task) async {
      if (!ready) return;
      _busy.value = true;
      try {
        final saved = await page.service.save(target, payload());
        if (!active || task.isCancelled) return;
        _saved = true;
        page.saved(saved);
      } catch (e) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (e) {
          ApiError(status: 401 || 403) => FeeIssue.denied,
          ApiError(status: 400 || 422) => FeeIssue.invalid,
          ApiError(status: 409 || 404) => FeeIssue.conflict,
          _ => FeeIssue.uncertain,
        };
      } finally {
        if (active && !task.isCancelled) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}
