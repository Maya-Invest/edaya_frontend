import 'dart:async';

import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_definition.dart';
import 'period_grid_controller.dart';

/// Editing infrastructure is owned by the editor's Levit scope.
class PeriodInputs {
  PeriodInputs(PeriodEditorController owner, TemplateRow row)
    : label = owner.input(owner.localName(row.label)),
      order = owner.input(row.order.toString()),
      start = owner.input(clock(row.start)),
      end = owner.input(clock(row.end)),
      rest = row.rest;
  final TextEditingController label, order, start, end;
  bool rest;
  TemplateRow get value => (
    label: slotName(label.text),
    order: int.tryParse(order.text, radix: 10) ?? 0,
    start: minutes(start.text) ?? -1,
    end: minutes(end.text) ?? -1,
    rest: rest,
  );
}

class PeriodEditorController extends LevitController {
  PeriodEditorController(this.grid, this.target, this.settings, this.confirm);
  final PeriodGridController grid;
  final GridTarget target;
  final SettingsController settings;
  final Future<bool> Function(BuildContext) confirm;
  final _rows = LxVar<List<TemplateRow>>([], isSensitive: true);
  final _preset = LxVar(Preset.secondary);
  final _days = LxVar<Set<Weekday>>({});
  final _half = LxVar<Set<Weekday>>({});
  final _dirty = LxVar(false);
  final _teaching = LxVar(true);
  final _day = LxVar(Weekday.monday);
  final _attempted = LxVar(false);
  final _acceptOverlap = LxVar(false);
  final _short = LxVar('', isSensitive: true);
  final inputs = <PeriodInputs>[];
  late final shortName = input('');
  late final focus = own(FocusNode());
  late final period = grid.find(target.slot);
  late final TemplateRow _initial;
  String _lastSuggestion = '';
  bool _saved = false;

  TextEditingController input(String text) =>
      own(TextEditingController(text: text));
  String localName(String name) =>
      slotName(name, english: settings.language == 'en');
  bool get wizard => target.action == GridAction.wizard;
  bool get deleting => target.action == GridAction.remove;
  bool get busy => grid.saving;
  bool get dirty => _dirty.value && !_saved;
  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      grid.editable &&
      grid.target == target;
  Preset get preset => _preset.value;
  SetupStep get step => grid.step;
  List<TemplateRow> get rows => _rows.value;
  Set<Weekday> get days => _days.value;
  Set<Weekday> get half => _half.value;
  Weekday get day => _day.value;
  bool get teaching => _teaching.value;
  bool get accepted => _acceptOverlap.value;
  int get existing => grid.slots(target.year).length;
  String get yearName =>
      grid.years.firstWhere((row) => row['id'] == target.year)['name'];
  List<PeriodSlot> get pending =>
      wizard ? expandTemplate(target.year, days, half, rows) : [single];
  PeriodSlot get single {
    final row = rows.single;
    final snapped = grid.defaults != null;
    return PeriodSlot(
      id: target.slot ?? '',
      year: target.year,
      label: row.label,
      shortName: _short.value,
      time: (
        day: day,
        start: snapped && row.start >= 0 ? snap(row.start) : row.start,
        end: snapped && row.end >= 0 ? snap(row.end) : row.end,
      ),
      rest: row.rest,
      teaching: teaching && !row.rest,
      order: row.order,
    );
  }

  int get conflicts => pending
      .where((slot) => grid.collision(target.year, slot.time, slot.id) != null)
      .length;
  bool get canSave =>
      !busy &&
      current &&
      (deleting || wizard || period == null || dirty) &&
      !(wizard && step == SetupStep.preview && conflicts > 0 && !accepted);
  PeriodIssue? get issue =>
      _attempted.value ? validate() ?? grid.issue : grid.issue;

  @override
  void onInit() {
    super.onInit();
    own(grid.router.guardExit(_exit));
    if (wizard) {
      _apply(Preset.secondary);
      return;
    }
    final p = period;
    final seed = grid.defaults;
    final order = grid
        .slots(target.year)
        .fold(1, (max, s) => s.order >= max ? s.order + 1 : max);
    _day.value = p?.time.day ?? seed?.day ?? grid.day;
    _teaching.value = p?.teaching ?? true;
    _initial = (
      label: p?.label ?? '',
      order: p?.order ?? order,
      start: p?.time.start ?? seed?.start ?? 480,
      end: p?.time.end ?? seed?.end ?? 525,
      rest: p?.rest ?? false,
    );
    shortName.text = p?.shortName ?? p?.label ?? '';
    _short.value = shortName.text;
    inputs.add(PeriodInputs(this, _initial));
    _rows.value = [_initial];
  }

  Future<bool> _exit(Uri uri) async {
    if (!current || uri == grid.router.address) return true;
    if (busy) return false;
    if (!dirty) return true;
    if (wizard &&
        uri.path == grid.router.address.path &&
        uri.queryParameters['modal'] == target.action.key &&
        uri.queryParameters['modalTarget'] == target.year &&
        uri.queryParameters['year'] == grid.yearId) {
      return true;
    }
    final context = grid
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && current && !busy;
  }

  void _apply(Preset value) {
    _preset.value = value;
    _days.value = Weekday.values.take(5).toSet();
    _half.value = value == Preset.wednesday ? {Weekday.wednesday} : {};
    _rows.value = templateFor(value);
    inputs
      ..clear()
      ..addAll(rows.map((row) => PeriodInputs(this, row)));
    _attempted.value = false;
    _acceptOverlap.value = false;
  }

  void selectPreset(Preset value) {
    if (!current || busy || value == preset) return;
    _apply(value);
    _dirty.value = true;
  }

  void changed() {
    if (!current || busy) return;
    _acceptOverlap.value = false;
    _rows.value = inputs.map((v) => v.value).toList();
    if (!wizard) {
      final label = rows.single.label;
      final suggestion = suggestShortName(label);
      if (period == null &&
          (shortName.text == _lastSuggestion || shortName.text.isEmpty) &&
          _lastSuggestion != suggestion) {
        shortName.text = suggestion;
      }
      _lastSuggestion = suggestion;
      _short.value = shortName.text;
    }
    _dirty.value =
        wizard ||
        period == null ||
        rows.single != _initial ||
        _short.value != (period?.shortName ?? period?.label) ||
        day != period?.time.day ||
        teaching != period?.teaching;
  }

  void setDay(Weekday value) {
    _day.value = value;
    changed();
  }

  void setTeaching(bool enabled) {
    _teaching.value = enabled;
    changed();
  }

  void setBreak(int index, bool rest) {
    inputs[index].rest = rest;
    if (!wizard) _teaching.value = !rest;
    changed();
  }

  void toggleDay(Weekday value, {bool halfDay = false}) {
    if (!current || busy) return;
    final target = halfDay ? _half : _days;
    final next = {...target.value};
    if (!next.remove(value)) next.add(value);
    target.value = next;
    _half.value = half.intersection(days);
    _dirty.value = true;
    _acceptOverlap.value = false;
  }

  void addRow() {
    if (!current || busy) return;
    final start = rows.last.end.clamp(0, 1394);
    final order = rows.fold(1, (n, row) => row.order >= n ? row.order + 1 : n);
    inputs.add(
      PeriodInputs(this, (
        label: '',
        order: order,
        start: start,
        end: start + 45,
        rest: false,
      )),
    );
    changed();
  }

  void removeRow(int i) {
    if (!current || busy || inputs.length < 2) return;
    inputs.removeAt(i);
    changed();
  }

  void accept(bool value) => _acceptOverlap.value = value;

  PeriodIssue? validate() {
    if (deleting) return null;
    if (wizard && days.isEmpty) return PeriodIssue.invalid;
    final items = pending;
    for (final item in items) {
      if (item.issue != null) return item.issue;
    }
    if (wizard) {
      for (final (index, a) in rows.indexed) {
        if (rows
            .skip(index + 1)
            .any((b) => a.start < b.end && a.end > b.start)) {
          return PeriodIssue.overlap;
        }
      }
    } else if (single.time != period?.time && conflicts > 0) {
      return PeriodIssue.overlap;
    }
    return null;
  }

  void back() {
    if (!wizard || step == SetupStep.preset) {
      grid.close();
      return;
    }
    _attempted.value = false;
    grid.replaceStep(
      step == SetupStep.preview ? SetupStep.tweak : SetupStep.preset,
    );
  }

  Future<void> submit() async {
    if (!canSave) return;
    if (wizard && step == SetupStep.preset) {
      grid.replaceStep(SetupStep.tweak);
      return;
    }
    _attempted.value = true;
    if (validate() != null) return;
    if (wizard && step == SetupStep.tweak) {
      _attempted.value = false;
      grid.replaceStep(SetupStep.preview);
      return;
    }
    if (wizard && conflicts > 0 && !accepted) return;
    await grid.save(
      deleting ? [] : pending,
      delete: deleting ? target.slot : null,
      saved: () => _saved = true,
    );
  }
}
