import '../../design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../stub.dart'
    if (dart.library.js_interop) '../../browser.dart'
    as browser;
import '../localization/labels.dart';
import '../lookup/school_lookup.dart';
import '../widgets/components.dart';

class EditorController extends LevitController with LevitTasksMixin {
  EditorController(
    this.feature,
    this.permission,
    this.action,
    Json initial,
    this.guard,
  ) : _values = LxVar<Json>(Map.unmodifiable(initial), isSensitive: true);
  final FeatureController feature;
  final String permission, action;
  final bool guard;
  final _mutation = Mutation();
  final _busy = LxVar(false), _dirty = LxVar(false);
  final _error = LxVar('', isSensitive: true);
  final LxVar<Json> _values;
  AdminSession get session => feature.workspace.session;
  bool get current => !isClosed && feature.current && feature.can(permission);
  bool get busy => _busy.value;
  bool get dirty => _dirty.value;
  String get error => _error.value;
  Json get values => _values.value;
  void change(String key, dynamic value) {
    if (busy || !current) return;
    _values.value = Map.unmodifiable({...values, key: value});
    _dirty.value = true;
  }

  late final bool Function() _navigationGuard = allowClose;
  bool allowClose() =>
      !current ||
      !busy &&
          (!guard ||
              !dirty ||
              browser.confirmDiscard(
                session.t(
                  'Discard unsaved changes?',
                  'Abandonner les modifications ?',
                ),
              ));
  @override
  void onInit() {
    super.onInit();
    session.allowNavigation = _navigationGuard;
  }

  void release() {
    if (identical(session.allowNavigation, _navigationGuard)) {
      session.allowNavigation = null;
    }
  }

  @override
  void requestCancel() {
    release();
    super.requestCancel();
  }

  Future<Json?> submit(
    Json Function() payload,
    Future<Json> Function(Json) send,
  ) async {
    if (!current || busy) return null;
    _busy.value = true;
    _error.value = '';
    try {
      return await runJoin<Json?>('submit', (task) async {
        final body = payload();
        if (body.containsKey('schoolId') &&
            '${body['schoolId'] ?? ''}'.isEmpty) {
          throw FormatException(
            session.t('Select a school', 'Sélectionnez une école'),
          );
        }
        return _mutation.run(
          feature.workspace.user,
          action,
          body,
          send,
          () => current && !task.isCancelled,
        );
      }, metadata: privateTask);
    } catch (e) {
      if (current) _error.value = message(session, e);
      return null;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

typedef Inputs = List<Widget> Function(Draft d);

class Draft {
  Draft(this.controller, this.text);
  final TextTheme text;
  final EditorController controller;
  Json get values => controller.values;
  AdminSession get s => controller.session;
  void change(String key, dynamic value) => controller.change(key, value);
  String getString(String key) => values[key]?.toString().trim() ?? '';
  Widget field(
    String key,
    String title, {
    bool optional = false,
    String? helper,
    int? min,
    int? max,
    int lines = 1,
  }) => TextFormField(
    key: ValueKey(key),
    initialValue: getString(key),
    maxLines: lines,
    decoration: InputDecoration(
      isDense: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      helperText: helper,
      helperMaxLines: 2,
      labelText: title,
      alignLabelWithHint: lines > 1,
    ),
    onChanged: (v) {
      change(key, min == null ? v.trim() : int.tryParse(v));
    },
    validator: (v) {
      final raw = v?.trim() ?? '';
      if (raw.isEmpty) return optional ? null : s.t('Required', 'Obligatoire');
      if (key == 'email' &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(raw)) {
        return s.t('Invalid email', 'Courriel invalide');
      }
      if (min != null) {
        final n = int.tryParse(raw);
        if (n == null || n < min || n > max!) return '$min – $max';
      }
      return null;
    },
  );
  Widget check(String key, String title) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(title, style: text.bodyMedium),
    value: values[key] == true,
    onChanged: (v) {
      change(key, v);
    },
  );
  Widget select(
    String key,
    String title,
    Map<String, String> items, {
    VoidCallback? after,
  }) => choice(title, getString(key), items, (v) {
    change(key, v);
    after?.call();
  });
  Widget multi(String key, String title, Iterable<String> items) {
    final selected = (values[key] as List? ?? []).cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.titleSmall),
        const SizedBox(height: Desk.micro),
        for (final id in items)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(label(s, id), style: text.bodyMedium),
            value: selected.contains(id),
            onChanged: (v) {
              change(
                key,
                v == true
                    ? [...selected, id]
                    : selected.where((e) => e != id).toList(),
              );
            },
          ),
      ],
    );
  }

  Widget school() => SchoolLookup(s.client, s.t('School', 'École'), (id) {
    change('schoolId', id);
  });
}

class Editor extends LScopedView<EditorController> {
  const Editor({
    super.key,
    required this.owner,
    required this.title,
    required this.fields,
    required this.initial,
    required this.action,
    required this.payload,
    required this.send,
    required this.submit,
    required this.permission,
    this.guard = false,
  });
  final FeatureController owner;
  final String title, action, submit, permission;
  final Inputs fields;
  final Json initial;
  final Json Function(Draft) payload;
  final Future<Json> Function(Json) send;
  final bool guard;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<EditorController>(
      () => EditorController(owner, permission, action, initial, guard),
    );
  }

  @override
  Widget buildView(BuildContext context, EditorController controller) {
    final c = controller;
    final draft = Draft(c, Theme.of(context).textTheme);
    final t = draft.s.t;
    final form = GlobalObjectKey<FormState>(c);
    Future<void> save() async {
      if (!form.currentState!.validate()) return;
      final result = await c.submit(() => payload(draft), send);
      if (result != null &&
          context.mounted &&
          c.current &&
          ModalRoute.of(context)?.isCurrent == true) {
        c.release();
        Navigator.pop(context, result);
      }
    }

    void close() {
      if (c.allowClose()) {
        c.release();
        Navigator.pop(context);
      }
    }

    return PopScope(
      canPop: !c.busy && !(guard && c.dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(Desk.group),
        title: Text(title),
        scrollable: true,
        content: SizedBox(
          width: Desk.maxForm,
          child: AbsorbPointer(
            absorbing: c.busy,
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.inset,
                children: [
                  ...fields(draft),
                  if (c.error.isNotEmpty) problem(context, c.error),
                  if (c.busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : close,
            child: Text(t('Close', 'Fermer')),
          ),
          FilledButton(onPressed: c.busy ? null : save, child: Text(submit)),
        ],
      ),
    );
  }
}
