import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'academic_calendar_controller.dart';
import 'academic_catalog.dart';

class CalendarEditorController extends LevitController {
  CalendarEditorController(
    this.parent,
    this.target,
    this.settings,
    this.confirm,
  );
  final AcademicCalendarController parent;
  final CalendarTarget target;
  final SettingsController settings;
  final Future<bool> Function(BuildContext) confirm;
  final _fields = LxVar<CalendarFields>((
    name: '',
    shortName: '',
    start: '',
    end: '',
    type: null,
  ), isSensitive: true);
  final _saved = LxVar(false);
  final _attempted = LxVar(false);
  late final CalendarFields _initial;
  late final name = own(TextEditingController());
  late final shortName = own(TextEditingController());
  late final start = own(TextEditingController());
  late final end = own(TextEditingController());
  late final focus = own(FocusNode());
  late String _language;

  CalendarFields get fields => _fields.value;
  CalendarAction get action => target.action;
  bool get creating =>
      action == CalendarAction.create || action == CalendarAction.createPeriod;
  bool get period =>
      action == CalendarAction.createPeriod ||
      action == CalendarAction.editPeriod;
  bool get unspecified => _initial.type == null;
  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      parent.current &&
      parent.target == target;
  bool get busy => parent.busy;
  bool get dirty => !_saved.value && _initial != fields;
  bool get canSubmit =>
      current &&
      !busy &&
      !_saved.value &&
      !parent.retryNeeded &&
      (!action.form || creating || dirty);
  CalendarIssue? get error => _attempted.value
      ? parent.catalog!.validate(target, fields) ?? parent.error
      : null;
  bool get dayFirst => _language == 'fr';
  String? get targetName => parent.catalog?.record(target)?.name;

  @override
  void onInit() {
    super.onInit();
    final catalog = parent.catalog!;
    final record = catalog.record(target);
    _language = settings.language;
    if (action == CalendarAction.create) {
      const label = '2027-2028';
      _fields.value = (
        name: label,
        shortName: label,
        start: '2027-09-01',
        end: '2028-07-02',
        type: null,
      );
    } else if (action == CalendarAction.createPeriod) {
      final types = catalog.forYear(record!.id).map((p) => p.type).toSet();
      _fields.value = (
        name: '',
        shortName: '',
        start: '',
        end: '',
        type: types.length == 1 ? types.first ?? 'trimester' : 'trimester',
      );
    } else {
      _fields.value = record!.fields;
    }
    _initial = fields;
    name.text = fields.name;
    shortName.text = fields.shortName;
    _showDates();
    own(parent.router.guardExit(_exit));
    LxWorker.onChangeDistinct(lxComputed(() => settings.language), (language) {
      _language = language;
      _showDates();
    });
  }

  void _showDates() {
    start.text = SchoolDates.displayDate(fields.start, _language);
    end.text = SchoolDates.displayDate(fields.end, _language);
  }

  Future<bool> _exit(Uri uri) async {
    if (!current || uri == parent.router.address) return true;
    if (busy) return false;
    if (!dirty) return true;
    final context = parent
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && current && !busy;
  }

  String _year(String start, String end) =>
      SchoolDates.civil(start) != null && SchoolDates.civil(end) != null
      ? '${start.substring(0, 4)}-${end.substring(0, 4)}'
      : '';

  void change({String? type, bool changeType = false}) {
    if (!current || busy) return;
    final a = SchoolDates.input(start.text, _language);
    final b = SchoolDates.input(end.text, _language);
    final old = fields;
    if (action == CalendarAction.create &&
        (a != old.start || b != old.end) &&
        (name.text.isEmpty || name.text == _year(old.start, old.end))) {
      final label = _year(a, b);
      if (label.isNotEmpty) name.text = label;
    }
    if (creating &&
        name.text != old.name &&
        (shortName.text.isEmpty ||
            shortName.text == suggestShortName(old.name))) {
      shortName.text = suggestShortName(name.text);
    }
    _fields.value = (
      name: name.text,
      shortName: shortName.text,
      start: a,
      end: b,
      type: changeType ? type : old.type,
    );
  }

  Future<void> chooseDate(
    bool first,
    Future<DateTime?> Function(DateTime?) picker,
  ) async {
    if (!current || busy) return;
    final date = await picker(
      SchoolDates.civil(first ? fields.start : fields.end),
    );
    if (!current || busy || date == null) return;
    (first ? start : end).text = SchoolDates.displayDate(
      SchoolDates.iso(date),
      _language,
    );
    change();
  }

  Future<void> submit() async {
    if (!canSubmit) return;
    _attempted.value = true;
    if (parent.catalog!.validate(target, fields) != null) return;
    await parent.commit(target, fields, () {
      if (current) _saved.value = true;
    });
  }
}
