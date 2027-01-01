import 'package:edaya_workbench/edaya_workbench.dart' show isDay;
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart';
import '../../core/errors.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import 'import_desk.dart';
import 'import_kind.dart';
import 'import_service.dart';
import 'import_text.dart';

/// An import before its first file. Nothing is created until there is one, so
/// looking around leaves nothing behind.
class ImportStart extends LevitController {
  ImportStart(this.session);
  final Session session;
  late final service = ImportService(session.desk);

  late final _mode = own('M'.lx);
  late final _date = own(''.lx);
  late final _sending = own(LxVar<String?>(null, isSensitive: true));

  String get mode => _mode();
  String get date => _date();

  /// The file on its way to the server.
  String? get sending => _sending();

  void set({String? mode, String? date}) => Levit.batch(() {
    _mode.value = mode ?? _mode.value;
    _date.value = date ?? _date.value;
  });

  /// The import made by an attempt whose files did not get through.
  (Json settings, String id)? _made;

  /// The imports there were before the first attempt. When an answer is lost,
  /// the one created since is used instead of making a second.
  Set<String>? _known;

  Future<String> _create() async {
    final settings = {
      'academicYearId': session.desk.yearId,
      'defaultOnExisting': _mode.value,
      'enrollmentEffectiveDate': _date.value.isEmpty ? null : _date.value,
    };
    if (_made case (final before, final id) when '$before' == '$settings') return id;
    final history = await service.history();
    final known = _known ??= {for (final row in history) row.id};
    final lost = history
        .where(
          (row) =>
              !known.contains(row.id) &&
              row.id != _made?.$2 &&
              service.owns(row) &&
              row['academicYearId'] == settings['academicYearId'] &&
              row['defaultOnExisting'] == settings['defaultOnExisting'],
        )
        .firstOrNull;
    final id = (lost ?? await service.create(settings)).id;
    _made = (settings, id);
    return id;
  }

  /// Starts the import with these files. Returns its id and, for the files
  /// that could not be taken, why.
  Future<({String id, List<String> failed})> send(
    ImportKind kind,
    List<PickedFile> files,
    Translate t,
  ) async {
    final failed = [
      for (final file in files)
        if (!ImportService.accepts(file)) notAccepted(file, t),
    ];
    final good = files.where(ImportService.accepts).toList();
    if (good.isEmpty) throw Refusal(failed.join('\n'));
    if (_date.value.isNotEmpty && !isDay(_date.value)) {
      throw Refusal(
        t('Enter the enrolment date again.', 'Saisissez de nouveau la date d’inscription.'),
      );
    }
    _sending.value = good.first.name;
    try {
      final id = await _create();
      final empty = await service.detail(id);
      var taken = 0;
      for (final file in good) {
        _sending.value = file.name;
        try {
          await service.upload(empty, kindFor(file, kind, files), file, null);
          taken++;
        } catch (error) {
          failed.add('${file.name}: ${describeError(error, t)}');
          if (forbidden(error)) break;
        }
      }
      if (taken == 0) throw Refusal(failed.join('\n'));
      return (id: id, failed: failed);
    } finally {
      if (!isClosed) _sending.value = null;
      session.touch(const ['imports']);
    }
  }
}
