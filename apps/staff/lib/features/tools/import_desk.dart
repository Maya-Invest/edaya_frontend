import 'dart:async';
import 'dart:convert';

import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../../core/browser.dart';
import '../../core/errors.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import 'import_kind.dart';
import 'import_service.dart';
import 'import_text.dart';

/// One reading of a value before and after the import.
typedef FieldChange = ({String field, String? old, String? next});

String notAccepted(PickedFile file, Translate t) =>
    '${file.name}: ${t('choose an Excel or CSV file of 5 MB at most.', 'choisissez un fichier Excel ou CSV de 5 Mo maximum.')}';

/// One import, kept up to date while it runs.
class ImportDesk extends LevitController with LevitTasksMixin, LevitTimeMixin {
  ImportDesk(this.session, this.id);
  final Session session;
  final String id;
  late final service = ImportService(session.desk);

  late final _detail = own(LxVar<ImportDetail?>(null, isSensitive: true));
  late final _failure = own(LxVar<Object?>(null));
  late final _busy = own(LxVar<String?>(null));
  late final _sending = own(LxVar<String?>(null, isSensitive: true));

  ImportDetail? get detail => _detail();
  Object? get failure => _failure();

  /// The step being carried out.
  String? get busy => _busy();

  /// The file on its way to the server.
  String? get sending => _sending();

  bool get owner => detail != null && service.owns(detail!.batch);
  bool get editable => owner && !detail!.running;

  /// Rows this person may not write keep the whole import from starting.
  bool get mayRun => detail!.lines
      .where((row) => row['outcome'] == 'pending')
      .every((row) => ImportKind.parse(row['type'])!.allowed(session.desk));

  // ------------------------------------------------------------------ rows

  late final _outcome = own(''.lx);
  late final _file = own(''.lx);
  late final _text = own(LxVar('', isSensitive: true));
  late final _page = own(0.lx);
  late final _open = own(LxVar<String?>(null));

  String get outcome => _outcome();
  String get file => _file();
  String get text => _text();
  int get page => _page();
  String? get opened => _open();

  void look({String? outcome, String? file, String? text}) => Levit.batch(() {
    _outcome.value = outcome ?? _outcome.value;
    _file.value = file ?? _file.value;
    _text.value = text ?? _text.value;
    _page.value = 0;
    _open.value = null;
  });

  void turn(int by) => _page.value += by;
  void open(String row) => _open.value = _open.value == row ? null : row;

  static bool warns(Json row) => row.list('issues').any((x) => x['severity'] == 'warning');

  late final matched = own(
    lxComputed(() {
      final wanted = plain(text.trim());
      final rows = [
        for (final row in detail?.lines ?? const <Json>[])
          if ((outcome.isEmpty ||
                  (outcome == 'warnings' ? warns(row) : row['outcome'] == outcome)) &&
              (file.isEmpty || row.obj('source')['fileId'] == file) &&
              (wanted.isEmpty || plain(row.obj('raw').values.join(' ')).contains(wanted)))
            row,
      ];
      // What needs someone comes first; the rest keeps the order of the files.
      return [
        for (final row in rows)
          if (_wrong(row)) row,
        for (final row in rows)
          if (!_wrong(row)) row,
      ];
    }, isSensitive: true),
  );

  static bool _wrong(Json row) =>
      const {'blocked', 'dependency_blocked', 'failed'}.contains(row['outcome']);

  /// How many rows of one file are to be corrected.
  int wrongIn(String file) =>
      detail!.lines.where((row) => _wrong(row) && row.obj('source')['fileId'] == file).length;

  /// How many rows stand where. While an import runs only these move.
  Map<String, int> get outcomes {
    final counts = detail!.counts;
    final looks = detail!.lines.where(warns).length;
    return {
      for (final key in importOutcomes)
        if (counts.i(key) > 0) key: counts.i(key),
      if (looks > 0) 'warnings': looks,
    };
  }

  // --------------------------------------------------------------- reading

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  void _apply(ImportDetail next) {
    final before = _detail.value;
    Levit.batch(() {
      _detail.value = next;
      _failure.value = null;
      if (before != null && before.revision != next.revision) {
        if (!next.lines.any((row) => row['id'] == _open.value)) _open.value = null;
        if (_page.value * 50 >= matched.value.length) _page.value = 0;
        if (!next.files.containsKey(_file.value)) _file.value = '';
      }
    });
    if (next.running) {
      debounce('progress', const Duration(seconds: 3), () => unawaited(load(quiet: true)));
    } else {
      cancelTimer('progress');
    }
    if (before?.running == true && !next.running) {
      // Rows of any kind may have been written.
      session.touchAll();
      unawaited(session.refreshSchool().catchError((Object _) {}));
    }
  }

  Future<void> load({bool quiet = false}) => runLatestOrNull<void>('read', (task) async {
    final now = _detail.value;
    try {
      final next = quiet && now != null && now.running
          ? await service.status(now)
          : await service.detail(id);
      if (!task.isCancelled && !isClosed) _apply(next);
    } catch (error) {
      if (task.isCancelled || isClosed) return;
      _failure.value = error;
      if (now?.running == true && !refused(error)) {
        debounce('progress', const Duration(seconds: 8), () => unawaited(load(quiet: true)));
      }
    }
  }, metadata: privateTask);

  // -------------------------------------------------------------- changing

  /// Takes one step. A lost answer is settled by reading where the import
  /// stands now, so nothing is ever started twice.
  Future<void> change(String action, [Json args = const {}]) async {
    _busy.value = action;
    try {
      final next = await service.change(_detail.value!, action, args);
      if (isClosed) return;
      _apply(next);
      if (const {'settings', 'cancel', 'confirm'}.contains(action)) await load();
    } catch (error) {
      if (!isClosed && !forbidden(error)) await load();
      rethrow;
    } finally {
      if (!isClosed) _busy.value = null;
      session.touch(const ['imports']);
    }
  }

  /// Sends files one after the other and says which one could not be taken.
  Future<int> upload(
    ImportKind kind,
    List<PickedFile> files,
    Translate t, {
    String? replace,
  }) async {
    final failed = <String>[];
    for (final file in files) {
      if (!ImportService.accepts(file)) {
        failed.add(notAccepted(file, t));
        continue;
      }
      _sending.value = file.name;
      try {
        await service.upload(_detail.value!, kindFor(file, kind, files), file, replace);
      } catch (error) {
        failed.add('${file.name}: ${describeError(error, t)}');
        if (forbidden(error)) break;
      }
      if (isClosed) return 0;
    }
    _sending.value = null;
    await load();
    session.touch(const ['imports']);
    if (failed.isNotEmpty) throw Refusal(failed.join('\n'));
    return files.length;
  }

  // ------------------------------------------------------------- decisions

  static const _choices = {'IMPORT_TARGET_DECISION_REQUIRED', 'IMPORT_REFERENCE_AMBIGUOUS'};

  /// Whether a person can settle this problem here, without a new file.
  bool settles(Json issue) =>
      editable &&
      detail!.validated &&
      issue.opt('column') != null &&
      _choices.contains(issue['code']);

  Future<void> resolve(String row, String field, {String? target}) => change('resolve', {
    'revision': _detail.value!.revision,
    'rowId': row,
    'field': field,
    'targetId': ?target,
    if (field == 'target') 'decision': target == null ? 'create' : 'update',
  });

  static const _people = {'students', 'guardians', 'teachers', 'staff'};

  /// Rows that may be about a record the school already has. Two people can
  /// share a name, so each of those is always looked at on its own.
  List<Json> get alike => [
    for (final row in detail!.lines)
      if (!_people.contains(row['type']) &&
          row.list('issues').any((x) => x['column'] == 'target' && settles(x)))
        row,
  ];

  /// Takes the record found for each of these rows, when only one was found.
  /// Returns how many are left to decide one by one.
  Future<int> useFound() async {
    final asked = alike;
    final choices = <Json>[
      for (final row in asked)
        // The check already names every record a row can be about.
        if (row.list('issues').firstWhere((x) => x['column'] == 'target')['candidates'] case [
          final String only,
        ])
          {'rowId': row.id, 'field': 'target', 'targetId': only, 'decision': 'update'},
    ];
    // One request takes 5,000 choices. Nearly every import needs only one.
    for (var i = 0; i < choices.length; i += 5000) {
      await change('resolve', {
        'revision': _detail.value!.revision,
        'rows': choices.skip(i).take(5000).toList(),
      });
      if (isClosed) return 0;
    }
    return asked.length - choices.length;
  }

  /// The column a problem is about, in the person's own words. References
  /// carry a technical scope that means nothing to them.
  static String? column(Json issue) {
    final column = issue.opt('column');
    if (column == null || column == 'target') return null;
    if (!column.startsWith('[')) return column;
    try {
      if (jsonDecode(column) case [_, final List<dynamic> fields, ...]) {
        final values = [
          for (final field in fields)
            if (field case {'value': final String value} when value.isNotEmpty) value,
        ];
        if (values.isNotEmpty) return values.join(' · ');
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static String? _shown(Json? row, String field) => row == null || !row.containsKey(field)
      ? null
      : switch (row[field]) {
          null => '',
          final String text => text,
          final Object value => jsonEncode(value),
        };

  static List<FieldChange> changes(Json row) {
    final before = row['current'] == null ? null : row.obj('current');
    final after = row['proposed'] == null ? null : row.obj('proposed');
    return [
      for (final key in {...?before?.keys, ...?after?.keys})
        (field: key, old: _shown(before, key), next: _shown(after, key)),
    ];
  }

  /// What a row is about, for people.
  static String title(Json row) {
    for (final source in ['proposed', 'current', 'raw']) {
      final name = personName(row.obj(source));
      if (name.isNotEmpty) return name;
    }
    final raw = row.obj('raw');
    return raw.opt('first_name') == null && raw.opt('last_name') == null
        ? ''
        : [?raw.opt('last_name'), ?raw.opt('first_name')].join(' ');
  }
}
