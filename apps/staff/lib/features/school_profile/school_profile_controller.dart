import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

enum ProfileSection {
  identity('identity', ['name', 'shortName']),
  issuing('issuing', [
    'issuingName',
    'postalAddress',
    'phone',
    'email',
    'schoolCode',
  ]),
  location('location', ['city', 'country', 'timeZone', 'financeCurrency']),
  timetable('timetable-settings', []),
  assets('assets', []);

  const ProfileSection(this.query, this.fields);
  final String query;
  final List<String> fields;
}

String shortName(String name) {
  for (final separator in ['—', ' - ']) {
    final parts = name.split(separator);
    if (parts.length > 1 && parts.last.trim().isNotEmpty) {
      return parts.last.trim();
    }
  }
  return name.trim().split(RegExp(r'\s+')).first;
}

enum ProfileNotice { failed, saved, refreshFailed, exported, exportFailed }

class SchoolProfileController extends LevitController with LevitTasksMixin {
  SchoolProfileController(this.work, this.shell, this.router);
  final Workspace work;
  final ShellDataController shell;
  final StaffRouter router;

  final _state = LxVar<LxStatus<Json>>(LxWaiting(), isSensitive: true);
  final _saving = LxVar(false);
  final _assetsBusy = LxVar(false);
  final _saved = LxVar<ProfileSection?>(null);
  ProfileSection? get saved =>
      notice == ProfileNotice.saved ? _saved.value : null;
  final _notice = LxVar<ProfileNotice?>(null);
  bool get current =>
      !isClosed &&
      !isClosing &&
      shell.current &&
      WorkspaceLink.schoolProfile.allows(work.can);
  bool get canEdit => current && work.can('SCHOOL_LIFECYCLE_MANAGE');
  bool get busy => _saving.value || _assetsBusy.value;
  bool get failed => _state.value is LxError;
  ProfileNotice? get notice => _notice.value;
  Json? get school => switch (_state.value) {
    LxSuccess<Json>(:final value) when current => value,
    _ => null,
  };
  ProfileSection? get active => !canEdit
      ? null
      : ProfileSection.values
            .where(
              (section) =>
                  section.query == router.address.queryParameters['modal'],
            )
            .firstOrNull;
  final anchors = {for (final s in ProfileSection.values) s: GlobalKey()};
  late final headings = {
    for (final s in ProfileSection.values)
      s: own(FocusNode(skipTraversal: true)),
  };

  @override
  void onInit() {
    super.onInit();
    own(router.guardExit((next) async => !current || !busy));
    var previous = active;
    LxWorker.onChangeDistinct(lxComputed(() => active), (next) {
      if (next != null || notice == ProfileNotice.failed) _notice.value = null;
      final target = next ?? previous;
      previous = next;
      if (target != null) _reveal(target);
    });
    unawaited(load());
  }

  void _reveal(ProfileSection section) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!current) return;
      final anchor = anchors[section]?.currentContext;
      if (anchor == null) return;
      if (section.fields.isEmpty || active == null) {
        headings[section]?.requestFocus();
      }
      Scrollable.ensureVisible(
        anchor,
        alignment: section == ProfileSection.identity ? .20 : .08,
      );
    });
  }

  void _apply(Json data) {
    if (data['id'] != work.schoolId || data['name'] is! String) {
      throw const FormatException('School response mismatch');
    }
    final value = {
      ...data,
      'shortName': data['shortName'] ?? shortName(data['name']),
    };
    shell.updateSchool(value);
    _state.value = LxSuccess(value);
  }

  Future<void> load() async {
    if (!current || _saving.value) return;
    final initial = school == null;
    if (initial) _state.value = LxWaiting();
    _notice.value = null;
    await runLatestOrNull<void>('school', (task) async {
      try {
        final data = await work.client.schools.get(work.schoolId);
        if (task.isCancelled || !current) return;
        _apply(data);
        if (initial && active != null) _reveal(active!);
      } catch (e, trace) {
        if (task.isCancelled || !current) return;
        if (initial) {
          _state.value = LxError(e, trace);
        } else {
          _notice.value = ProfileNotice.refreshFailed;
        }
      }
    }, metadata: privateTask);
  }

  Uri _address(ProfileSection? section) {
    final params = {...router.address.queryParametersAll}
      ..remove('modal')
      ..remove('modalTab');
    if (section != null) params['modal'] = [section.query];
    return router.address.replace(queryParameters: params);
  }

  void edit(ProfileSection section) {
    if (canEdit && !busy && school != null && active != section) {
      router.open(_address(section));
    }
  }

  void closeEditor() {
    if (!busy && current && active != null) router.replaceQuery(_address(null));
  }

  void setAssetBusy(bool value) {
    if (current) _assetsBusy.value = value;
  }

  Future<bool> save(Json patch) async {
    final section = active;
    if (section == null ||
        !canEdit ||
        school == null ||
        _saving.value ||
        patch.containsKey('schoolId') ||
        patch.isEmpty) {
      return false;
    }
    _saving.value = true;
    _notice.value = null;
    taskEngine.cancel('school');
    try {
      final data = await work.client.updateSchoolConfiguration({
        ...patch,
        'schoolId': work.schoolId,
      });
      if (!canEdit || active != section) return false;
      _apply(data);
      if (section != ProfileSection.assets) {
        _saved.value = section;
        _notice.value = ProfileNotice.saved;
        _saving.value = false;
        router.replaceQuery(_address(null));
      }
      return true;
    } catch (_) {
      if (current) _notice.value = ProfileNotice.failed;
      return false;
    } finally {
      if (!isClosed && !isClosing) _saving.value = false;
    }
  }

  void export() {
    final data = school;
    if (data == null) return;
    final keys = ProfileSection.values.expand((section) => section.fields);
    try {
      downloadCsv('school-settings.csv', [keys, keys.map((key) => data[key])]);
      _notice.value = ProfileNotice.exported;
    } catch (_) {
      _notice.value = ProfileNotice.exportFailed;
    }
  }
}
