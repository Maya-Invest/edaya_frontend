import 'dart:async';
import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

enum TemplateAction { create, edit, archive }

typedef TemplateTarget = ({TemplateAction mode, Json? record});

class FeedbackTemplatesController extends ReadController<List<Json>>
    with LevitTimeMixin {
  FeedbackTemplatesController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  Uri get uri => shell.router.address;
  bool _has(String name) => work
      .scopes('FAMILY_FEEDBACK_CAMPAIGN_$name')
      .whereType<SchoolGrantScope>()
      .isNotEmpty;
  bool get manage => _has('MANAGE');
  @override
  bool get canLoad => work.can('WORKSPACE_ACCESS') && (manage || _has('READ'));
  bool get active => current && canLoad && shell.route.milestone?.id == 'R037';
  final _include = LxVar(false);
  bool get archived => _include.value;
  final _notice = LxVar<TemplateAction?>(null);
  TemplateAction? get notice => _notice.value;
  String get _q => uri.queryParameters['q'] ?? '';
  late final _term = own(LxVar(_q, isSensitive: true));
  late final search = own(TextEditingController(text: _q));
  late final scroll = own(ScrollController());
  String? get action => uri.queryParameters['modal'];
  TemplateTarget? get target {
    if (!manage) return null;
    final mode = TemplateAction.values
        .where((m) => m.name == action)
        .firstOrNull;
    if (mode == null) return null;
    if (mode == TemplateAction.create) return (mode: mode, record: null);
    final record = data
        ?.where(
          (r) =>
              r['id'] == uri.queryParameters['modalTarget'] &&
              r['archivedAt'] == null,
        )
        .firstOrNull;
    return record == null ? null : (mode: mode, record: record);
  }

  bool get unavailable =>
      target == null && TemplateAction.values.any((m) => m.name == action);
  List<Json> get visible {
    final term = _term.value.trim().toLowerCase();
    return (data ?? const <Json>[])
        .where(
          (item) => "${item['title']} ${item['description'] ?? ''}"
              .toLowerCase()
              .contains(term),
        )
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _q, isSensitive: true), (value) {
      cancelTimer('search');
      _term.value = value;
      if (search.text != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
  }

  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    // The Rust list returns an array. The generated query wrapper expects a map.
    final result = await work.client.requestRoute<List<dynamic>>(
      'POST',
      '/core/queries/list-family-feedback-templates',
      body: {'includeArchived': archived},
    );
    return rows(result).map(validated).toList();
  }

  Json validated(Json record) {
    if (record['id'] is! String ||
        record['id'] == '' ||
        record['schoolId'] != null && record['schoolId'] != work.schoolId) {
      throw const FormatException('Invalid feedback template');
    }
    final questions = rows(record['questions']).toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order']));
    return {...record, 'questions': questions};
  }

  Uri _address(TemplateAction? mode, [String? id]) {
    final params = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (key, _) => const {'modal', 'modalTarget', 'q'}.contains(key),
      );
    if (_term.value.trim().isNotEmpty) params['q'] = _term.value.trim();
    if (mode != null) params['modal'] = mode.name;
    if (id != null) params['modalTarget'] = id;
    return uri.replace(queryParameters: params);
  }

  void type(String value) {
    _term.value = value;
    debounce('search', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    cancelTimer('search');
    if (!active || action != null) return;
    _term.value = value;
    shell.router.replaceQuery(_address(null));
  }

  void toggleArchived() => include(!archived);
  void include(bool value) {
    if (!active || target != null) return;
    _include.value = value;
    _notice.value = null;
    unawaited(refresh());
  }

  void open(TemplateAction mode, [Json? record]) {
    if (!active || !manage || record?['archivedAt'] != null) return;
    _notice.value = null;
    cancelTimer('search');
    shell.router.open(_address(mode, record?['id']));
  }

  void closeEditor() {
    if (active) shell.router.replaceQuery(_address(null));
  }

  void update(TemplateAction mode, Json item) {
    if (!active) return;
    final result = [
      if (archived || item['archivedAt'] == null) item,
      for (final row in data!)
        if (row['id'] != item['id'])
          if (item['isDefault'] == true && row['isDefault'] == true)
            {...row, 'isDefault': false}
          else
            row,
    ];
    publish(result);
    _notice.value = mode;
    closeEditor();
  }
}

typedef QuestionFields = ({
  String id,
  TextEditingController label,
  TextEditingController description,
});

enum TemplateIssue { access, inUse, save }

class FeedbackEditorController extends LevitController with LevitTasksMixin {
  FeedbackEditorController(this.parent, this.target, this.confirm);
  final FeedbackTemplatesController parent;
  final TemplateTarget target;
  final Future<bool> Function(BuildContext) confirm;
  Json? get record => target.record;
  late final String id = record?['id'] ?? newUuid();
  late final title = own(TextEditingController(text: record?['title']));
  late final description = own(
    TextEditingController(text: record?['description']),
  );
  late final _comments = own(LxVar<bool>(record?['allowComment'] ?? true));
  late final _default = own(LxVar<bool>(record?['isDefault'] ?? false));
  bool get comments => _comments.value;
  bool get isDefault => _default.value;
  final _questions = LxVar<List<QuestionFields>>([], isSensitive: true);
  List<QuestionFields> get questions => List.unmodifiable(_questions.value);
  final _saving = LxVar(false);
  final _issue = LxVar<TemplateIssue?>(null);
  TemplateIssue? get issue => _issue.value;
  bool get saving => _saving.value;
  bool get archive => target.mode == TemplateAction.archive;
  bool get active =>
      !isClosed && parent.active && parent.manage && parent.target == target;
  final _revision = LxVar(0);
  late final String _original;
  bool _saved = false;
  String? _signature;
  String _request = newUuid();
  QuestionFields _fields([Json? q]) => (
    id: q?['id'] ?? newUuid(),
    label: own(TextEditingController(text: q?['label'])),
    description: own(TextEditingController(text: q?['description'])),
  );

  @override
  void onInit() {
    super.onInit();
    final items = rows(record?['questions'] ?? []);
    _questions.value = items.isEmpty
        ? [_fields()]
        : items.map(_fields).toList();
    _original = jsonEncode(_payload);
    own(parent.shell.router.guardExit(_guard));
  }

  Json get _payload {
    final note = description.text.trim();
    return {
      'id': id,
      if (!archive) ...{
        'title': title.text.trim(),
        if (note.isNotEmpty || record != null)
          'description': note.isEmpty ? null : note,
        'allowComment': comments,
        'isDefault': isDefault,
        'questions': [
          for (final (i, q) in questions.indexed)
            {
              'id': q.id,
              'order': i + 1,
              'label': q.label.text.trim(),
              if (q.description.text.trim().isNotEmpty)
                'description': q.description.text.trim(),
            },
        ],
      },
    };
  }

  bool get dirty => !archive && jsonEncode(_payload) != _original;
  bool get valid {
    _revision.value;
    return !saving &&
        (archive ||
            title.text.trim().isNotEmpty &&
                questions.isNotEmpty &&
                questions.length <= 20 &&
                questions.every((q) => q.label.text.trim().isNotEmpty) &&
                dirty);
  }

  void changed([String? _]) {
    _revision.value++;
    _issue.value = null;
  }

  void toggleComments(bool value) {
    if (!saving) _comments.value = value;
  }

  void toggleDefault(bool value) {
    if (!saving) _default.value = value;
  }

  void add() {
    if (saving || questions.length >= 20) return;
    _questions.value = [...questions, _fields()];
  }

  void remove(int index) {
    if (saving || questions.length <= 1) return;
    _questions.value = [...questions]..removeAt(index);
  }

  void move(int index, int delta) {
    final to = index + delta;
    if (saving || to < 0 || to >= questions.length) return;
    final next = [...questions];
    next.insert(to, next.removeAt(index));
    _questions.value = next;
  }

  Future<bool> _guard(Uri next) async {
    if (_saved || !active) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = parent
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && active && !saving;
  }

  void cancel() {
    if (!saving && active) parent.closeEditor();
  }

  Future<void> save() async {
    if (!active || !valid) return;
    final payload = _payload;
    final signature = jsonEncode(payload);
    if (_signature != signature) {
      _request = newUuid();
      _signature = signature;
    }
    payload['requestId'] = _request;
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('save', (task) async {
      try {
        final api = parent.work.client;
        final result = await switch (target.mode) {
          TemplateAction.create => api.createFamilyFeedbackTemplate(payload),
          TemplateAction.edit => api.updateFamilyFeedbackTemplate(payload),
          TemplateAction.archive => api.archiveFamilyFeedbackTemplate(payload),
        };
        if (!active || task.isCancelled) return;
        final item = parent.validated(result);
        if (item['id'] != id || (item['archivedAt'] != null) != archive) {
          throw const FormatException();
        }
        _saved = true;
        parent.update(target.mode, item);
      } catch (error) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => TemplateIssue.access,
          ApiError(body: {'code': 'FAMILY_FEEDBACK_TEMPLATE_IN_USE'}) =>
            TemplateIssue.inUse,
          _ => TemplateIssue.save,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(parent.session.restore());
        }
      } finally {
        if (!isClosed) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
