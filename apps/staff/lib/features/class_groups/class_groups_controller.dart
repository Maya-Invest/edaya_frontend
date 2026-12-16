import 'dart:async';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/grade_levels/grade_level.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_controller.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

class ClassGroup {
  ClassGroup(Json row)
    : id = row['id'],
      levelId = row['gradeLevelId'],
      yearId = row['academicYearId'],
      name = row['name'],
      shortName = row['shortName'] ?? row['name'],
      staffId = row['homeroomStaffId'],
      capacity = row['capacity'],
      daily = row['attendanceMode'] == 'daily';
  final String id, levelId, yearId, name, shortName;
  final String? staffId;
  final int? capacity;
  final bool daily;
}

/// Follow the current class naming scheme, filling the first free suffix.
/// Rust switches to numbers after J, including for alphabetical classes.
String suggestClassName(String name, Iterable<String> siblings) {
  final label = name.trim();
  if (label.isEmpty) return '';
  final taken = siblings.toSet();
  final suffixes = taken
      .where((s) => s.startsWith(label))
      .map((s) => s.substring(label.length).trim())
      .where((s) => s.isNotEmpty);
  final letters =
      suffixes.isNotEmpty && suffixes.every(RegExp(r'^[a-zA-Z]$').hasMatch);
  for (var index = 0; ; index++) {
    final suffix = letters && index < 10 ? 'ABCDEFGHIJ'[index] : '${index + 1}';
    final suggestion = '$label $suffix';
    if (!taken.contains(suggestion)) return suggestion;
  }
}

class ClassGroupsController extends LevitController with LevitTimeMixin {
  ClassGroupsController(this.page, this.level);
  final GradeLevelsController page;
  final GradeLevel level;
  Uri get uri => page.uri;
  bool get here =>
      !isClosed &&
      page.here &&
      page.classes &&
      page.tab == StructureTab.classes &&
      page.selected?.id == level.id;
  bool get canCreate => here && page.configure && page.work.yearId != null;
  bool get creating => uri.queryParameters['modal'] == 'create';
  String get _query => uri.queryParameters['q'] ?? '';
  late final search = own(TextEditingController(text: _query));
  late final _term = own(LxVar(_query, isSensitive: true));
  late final table = TablePreferences(page.work, 'ClassGroupsList', const [
    'count',
    'attendance',
  ]);
  late final _columns = own(LxVar(table.read()));
  bool visible(String column) => _columns.value.contains(column);
  void toggle(String column) {
    if (!here || !table.optional.contains(column)) return;
    final set = {..._columns.value};
    if (!set.remove(column)) set.add(column);
    _columns.value = set;
    table.save(set);
  }

  ShellDataController? get shell {
    final data = scope?.findOrNull<ShellDataController>();
    return data != null && identical(data.work, page.work) ? data : null;
  }

  Map<String, int> get counts =>
      shell?.activeEnrollmentCountsByClass ?? const {};
  int? count(ClassGroup group) => counts[group.id];
  late final _groups = lxComputed(() {
    final raw = page.data?.classes ?? const <Json>[];
    return raw
        .where((c) => c['gradeLevelId'] == level.id)
        .map(ClassGroup.new)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }, isSensitive: true);
  List<ClassGroup> get groups => _groups.value;
  ClassGroup? get selected =>
      groups.where((c) => c.id == page.classId).firstOrNull;

  bool get assignments => uri.pathSegments.last == 'assignments';
  void chooseTab(bool staff) {
    if (!here || selected == null || assignments == staff) return;
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget');
    page.shell.router.open(
      uri.replace(
        pathSegments: [
          ...StructureTab.classes.path.split('/'),
          selected!.id,
          staff ? 'assignments' : 'profile',
        ],
        queryParameters: fields,
      ),
    );
  }

  bool get editing => page.modal == 'edit' && selected != null;
  void open(ClassGroup group) {
    if (!here || !groups.any((row) => row.id == group.id)) return;
    cancelTimer('search');
    final address = _address();
    page.shell.router.open(
      address.replace(
        pathSegments: [
          ...StructureTab.classes.path.split('/'),
          group.id,
          'profile',
        ],
      ),
    );
  }

  void back() {
    if (here) {
      page.shell.router.open(
        _address().replace(path: StructureTab.classes.path),
      );
    }
  }

  void edit() {
    if (!canCreate || selected == null || page.modal != null) return;
    page.shell.router.open(
      uri.replace(
        queryParameters: {...uri.queryParametersAll, 'modal': 'edit'},
      ),
    );
  }

  List<ClassGroup> get matches {
    final q = _term.value.trim().toLowerCase();
    if (q.isEmpty) return groups;
    return groups
        .where(
          (c) => [
            c.name,
            c.id,
            level.name,
          ].any((s) => s.toLowerCase().contains(q)),
        )
        .toList();
  }

  final _exported = LxVar<bool?>(null);
  bool? get exported => _exported.value;
  Iterable<List<Object?>> get csv sync* {
    yield ['name', 'gradeLevel', 'studentCount', 'attendanceMode'];
    for (final c in matches) {
      yield [c.name, level.name, count(c), c.daily ? 'daily' : 'session'];
    }
  }

  void export() {
    if (!here || matches.isEmpty) return;
    try {
      downloadCsv('class-groups.csv', csv);
      _exported.value = true;
    } catch (_) {
      _exported.value = false;
    }
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (
      value,
    ) {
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

  void type(String text) {
    _term.value = text;
    _exported.value = null;
    if (text.trim().isEmpty) return submit(text);
    debounce('search', const Duration(milliseconds: 250), () => submit(text));
  }

  void submit(String text) {
    cancelTimer('search');
    if (!here || page.modal != null) return;
    _term.value = text;
    if (_query != text.trim()) page.shell.router.replaceQuery(_address());
  }

  Uri _address({bool create = false}) {
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('q')
      ..remove('modal');
    final q = _term.value.trim();
    if (q.isNotEmpty) fields['q'] = q;
    if (create) fields['modal'] = 'create';
    fields['gradeLevel'] = level.id;
    return uri.replace(queryParameters: fields);
  }

  void create() {
    if (!canCreate || page.modal != null) return;
    cancelTimer('search');
    page.shell.router.open(_address(create: true));
  }

  void closeEditor({bool saved = false}) {
    if (!here || !(creating || editing)) return;
    page.shell.router.replaceQuery(_address());
    if (saved) {
      unawaited(shell?.refreshClasses());
      unawaited(page.refresh());
    }
  }
}
