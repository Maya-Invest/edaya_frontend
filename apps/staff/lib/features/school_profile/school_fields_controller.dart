import 'dart:async';

import 'package:edaya_staff/common/models/record.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'school_profile_controller.dart';

enum FieldIssue { missing, currency, email }

FieldIssue? schoolFieldIssue(String key, String input) {
  final value = input.trim();
  if (const {'name', 'shortName', 'timeZone'}.contains(key) && value.isEmpty) {
    return FieldIssue.missing;
  }
  if (value.isEmpty) return null;
  if (key == 'financeCurrency' && !RegExp(r'^[a-zA-Z]{3}$').hasMatch(value)) {
    return FieldIssue.currency;
  }
  if (key == 'email' && !RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(value)) {
    return FieldIssue.email;
  }
  return null;
}

class SchoolFieldsController extends LevitController {
  SchoolFieldsController(this.parent, this.section, this.confirm);
  final SchoolProfileController parent;
  final ProfileSection section;
  final Future<bool> Function(BuildContext) confirm;
  final fields = <String, TextEditingController>{};
  final focus = <String, FocusNode>{};
  final _issues = LxVar(<String, FieldIssue>{});
  FieldIssue? issue(String key) => _issues.value[key];
  late final Json _initial;
  Completer<bool>? _pending;
  bool _saved = false;

  @override
  void onInit() {
    super.onInit();
    _initial = parent.school!;
    for (final key in section.fields) {
      fields[key] = own(TextEditingController(text: _initial[key] ?? ''));
      focus[key] = own(FocusNode());
    }
    own(parent.router.guardExit(_leave));
  }

  bool get dirty =>
      fields.entries.any((e) => e.value.text != (_initial[e.key] ?? ''));
  Future<bool> _leave(Uri next) async {
    if (!parent.current || _saved) return true;
    if (_pending != null) return _pending!.future;
    if (!dirty) return true;
    final context = parent
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null &&
        await confirm(context) &&
        parent.current &&
        !parent.busy;
  }

  void changed(String key) {
    if (issue(key) != null) _issues.value = {..._issues.value}..remove(key);
  }

  Future<void> submit() async {
    if (parent.busy || _pending != null || parent.active != section) return;
    final errors = <String, FieldIssue>{};
    final values = <String, dynamic>{};
    for (final entry in fields.entries) {
      final key = entry.key;
      final value = entry.value.text.trim();
      final problem = schoolFieldIssue(key, value);
      if (problem != null) errors[key] = problem;
      values[key] = key == 'financeCurrency'
          ? value.toUpperCase()
          : value.isEmpty
          ? null
          : value;
    }
    _issues.value = errors;
    if (errors.isNotEmpty) {
      focus[errors.keys.first]!.requestFocus();
      return;
    }
    final pending = _pending = Completer<bool>();
    try {
      _saved = await parent.save(values);
    } finally {
      _pending = null;
      pending.complete(_saved);
    }
  }
}
