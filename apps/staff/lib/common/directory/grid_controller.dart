import 'package:levit_flutter/levit_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/common/directory/grid_source.dart';

class GridController extends LevitController {
  GridController(this.directory, this.settings, {this.actions});
  final Widget Function(Json)? actions;
  final DirectoryController directory;
  final SettingsController settings;

  late final _fields = lxComputed(
    () => directory.fields(StaffLabels(settings.language)),
    isSensitive: true,
  );
  List<Field> get fields => _fields.value;
  List<Json> get records => directory.data?.records ?? const [];
  int get total => directory.data?.total ?? 0;
  late final GridSource source;
  @override
  void onInit() {
    super.onInit();
    source = own(
      GridSource(directory.open, actions: actions),
      dispose: (source) => source.dispose(),
    );
    final snapshot = lxComputed(
      () => (records: records, fields: fields, selected: directory.selected),
      isSensitive: true,
    );
    final initial = snapshot.value;
    source.update(initial.records, initial.fields, initial.selected);
    LxWorker.onChangeDistinct(snapshot, (next) {
      if (!isClosed) source.update(next.records, next.fields, next.selected);
    });
  }
}
