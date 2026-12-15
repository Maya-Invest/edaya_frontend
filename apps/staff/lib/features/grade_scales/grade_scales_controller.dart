import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'grade_scale.dart';

enum ScaleAction {
  create('create'),
  edit('edit'),
  delete('delete'),
  addInterval('add-interval'),
  editInterval('edit-interval'),
  deleteInterval('delete-interval');

  const ScaleAction(this.key);
  final String key;
  bool get metadata => this == create || this == edit;
  bool get deleting => this == delete || this == deleteInterval;
  bool get targetsInterval => this == editInterval || this == deleteInterval;
}

typedef ScaleTarget = ({
  ScaleAction action,
  GradeScale? scale,
  GradeInterval? interval,
});
typedef Sample = ({TextEditingController field, String? result, bool entered});

class GradeScalesController extends ReadController<List<GradeScale>>
    with LevitTimeMixin {
  GradeScalesController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  bool get here => current && shell.route.milestone?.id == 'R039';
  bool _school(String grant) =>
      work.scopes(grant).whereType<SchoolGrantScope>().isNotEmpty;
  @override
  bool get canLoad =>
      WorkspaceLink.gradeScales.allows(work.can) &&
      (_school('GRADE_SCALE_CONFIGURE') || _school('REPORT_CARD_CONFIGURE'));
  bool get manage => canLoad && _school('GRADE_SCALE_CONFIGURE');
  Uri get uri => shell.router.address;
  String get _query => uri.queryParameters['q'] ?? '';
  late final search = own(TextEditingController(text: _query));
  late final _term = own(LxVar(_query, isSensitive: true));
  bool get filtered => _term.value.trim().isNotEmpty;
  final _samples = LxVar(<String, String>{}, isSensitive: true);
  final _fields = <String, TextEditingController>{};
  final _exported = LxVar<bool?>(null);
  bool? get exported => _exported.value;
  late final _matches = lxComputed(() {
    final q = _term.value.trim().toLowerCase();
    final scales = data ?? const <GradeScale>[];
    if (q.isEmpty) return scales;
    return scales
        .where(
          (scale) => '${scale.name} ${scale.searchDescription}'
              .toLowerCase()
              .contains(q),
        )
        .toList();
  }, isSensitive: true);
  List<GradeScale> get matches => _matches.value;
  String? get expanded =>
      uri.queryParameters['scale'] ?? matches.firstOrNull?.id;

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (q) {
      cancelTimer('search');
      _term.value = q;
      if (search.text != q) {
        search.value = TextEditingValue(
          text: q,
          selection: TextSelection.collapsed(offset: q.length),
        );
      }
    });
  }

  @override
  Future<List<GradeScale>> read(LevitTaskContext task) async {
    final raw = await work.client.gradeScales.listAll({
      'schoolId': work.schoolId,
    });
    final records = raw.map(GradeScale.new).toList();
    final ids = <String>{};
    if (records.any((s) => s.schoolId != work.schoolId || !ids.add(s.id))) {
      throw const FormatException('Invalid school scale');
    }
    if (current) {
      for (final scale in records) {
        _register(scale);
      }
    }
    return records;
  }

  void _register(GradeScale scale) {
    _fields.putIfAbsent(scale.id, () => own(TextEditingController()));
  }

  Sample sample(GradeScale scale) {
    final text = _samples.value[scale.id] ?? '';
    return (
      field: _fields[scale.id]!,
      entered: text.trim().isNotEmpty,
      result: scale.lookup(text)?.title,
    );
  }

  void test(GradeScale scale, String input) =>
      _samples.value = {..._samples.value, scale.id: input};

  Uri _address({String? expand, ScaleTarget? editor}) {
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget')
      ..remove('modalStep')
      ..remove('modalTab')
      ..remove('q');
    final q = _term.value.trim();
    if (q.isNotEmpty) fields['q'] = q;
    if (expand != null) fields['scale'] = expand;
    if (editor != null) {
      fields['modal'] = editor.action.key;
      if (editor.scale != null) {
        fields['modalTarget'] = [
          editor.scale!.id,
          ?editor.interval?.id,
        ].join('/');
      }
    }
    return uri.replace(queryParameters: fields);
  }

  void type(String value) {
    _term.value = value;
    _exported.value = null;
    if (value.trim().isEmpty) return submit(value);
    debounce('search', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    cancelTimer('search');
    if (!here || uri.queryParameters.containsKey('modal')) return;
    _term.value = value;
    if (value.trim() != _query) shell.router.replaceQuery(_address());
  }

  void clear() {
    search.clear();
    submit('');
  }

  void toggle(GradeScale scale) {
    if (!here || !matches.contains(scale)) return;
    cancelTimer('search');
    shell.router.open(
      _address(expand: expanded == scale.id ? 'none' : scale.id),
    );
  }

  Iterable<List<Object?>> get csv sync* {
    yield ['name', 'minScore', 'maxScore', 'intervals', 'default'];
    for (final scale in matches) {
      yield [
        scale.name,
        scoreText(scale.minimum),
        scoreText(scale.maximum),
        scale.intervals.length,
        scale.isDefault ? 'default' : '',
      ];
    }
  }

  void export() {
    if (!here || !canLoad || data == null) return;
    try {
      downloadCsv('grade-scales.csv', csv);
      _exported.value = true;
    } catch (_) {
      _exported.value = false;
    }
  }

  ScaleAction? get _action => ScaleAction.values
      .where((a) => a.key == uri.queryParameters['modal'])
      .firstOrNull;
  bool get invalidTarget => _action != null && data != null && target == null;

  bool allows(ScaleAction action, GradeScale? scale, GradeInterval? interval) {
    if (!manage || data == null) return false;
    if (action == ScaleAction.create) return scale == null && interval == null;
    if (scale == null || !data!.contains(scale)) return false;
    return switch (action) {
      ScaleAction.edit => interval == null,
      ScaleAction.delete => interval == null && !scale.isDefault,
      ScaleAction.addInterval => interval == null && scale.continuous,
      ScaleAction.editInterval =>
        scale.continuous &&
            interval?.id != null &&
            scale.intervals.contains(interval),
      ScaleAction.deleteInterval =>
        interval != null && scale.removable(interval),
      _ => false,
    };
  }

  ScaleTarget? get target {
    final action = _action;
    if (action == null || data == null || !manage) return null;
    final ids =
        uri.queryParameters['modalTarget']?.split('/') ?? const <String>[];
    if (ids.length !=
        (action == ScaleAction.create
            ? 0
            : action.targetsInterval
            ? 2
            : 1)) {
      return null;
    }
    final scale = data!.where((s) => s.id == ids.firstOrNull).firstOrNull;
    final item = action.targetsInterval
        ? scale?.intervals.where((row) => row.id == ids.last).firstOrNull
        : null;
    if (!allows(action, scale, item)) return null;
    return (action: action, scale: scale, interval: item);
  }

  late final addFocus = own(FocusNode());
  void create() => open(ScaleAction.create);
  void open(ScaleAction action, [GradeScale? scale, GradeInterval? interval]) {
    if (!here || _action != null || !allows(action, scale, interval)) return;
    cancelTimer('search');
    _exported.value = null;
    shell.router.open(
      _address(editor: (action: action, scale: scale, interval: interval)),
    );
  }

  void dismiss({String? expand}) {
    if (!here || _action == null) return;
    shell.router.replaceQuery(_address(expand: expand));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (here && _action == null && addFocus.context != null) {
        addFocus.requestFocus();
      }
    });
  }

  void committed(ScaleTarget task, GradeScale saved) {
    final deleting = task.action == ScaleAction.delete;
    if (!deleting) _register(saved);
    publish([if (!deleting) saved, ...data!.where((s) => s.id != saved.id)]);
    dismiss(expand: deleting ? (matches.firstOrNull?.id ?? 'none') : saved.id);
  }
}
