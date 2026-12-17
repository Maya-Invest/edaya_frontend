import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'permission_profile_service.dart';

enum ProfileAction { create, edit, delete }

enum ProfileNotice { saved, deleted, exported, exportFailed, missing }

typedef EditorTarget = ({ProfileAction action, PermissionProfile? profile});

class PermissionProfilesController extends ReadController<PermissionCatalog>
    with LevitTimeMixin {
  PermissionProfilesController(super.session, super.work, this.router);
  final StaffRouter router;
  static const path = '/configuration/permission-profiles';
  static const modalKeys = {'modal', 'modalTarget', 'modalTab', 'modalStep'};
  late final api = PermissionProfileService(work, () => current);
  late final field = own(TextEditingController(text: query));
  late final createFocus = own(FocusNode());
  late final detailFocus = own(FocusNode());
  final _rowFocus = <String, FocusNode>{};
  FocusNode rowFocus(String id) =>
      _rowFocus.putIfAbsent(id, () => own(FocusNode()));
  final _notice = LxVar<ProfileNotice?>(null);
  ProfileNotice? get notice => _notice.value;
  final _draft = LxVar('', isSensitive: true);
  Uri get uri => router.address;
  String get query => uri.queryParameters['q']?.trim() ?? '';
  bool get accountOpen => uri.queryParameters['modal'] == 'account-profile';
  @override
  bool get canLoad => WorkspaceLink.permissionProfiles.allows(work.can);
  @override
  bool get current =>
      super.current &&
      session.account?.id == work.account.id &&
      canLoad &&
      WorkspaceNavigation.resolve(uri)?.link ==
          WorkspaceLink.permissionProfiles;
  bool get manage => current && work.can('ACCESS_CONTROL_MANAGE');
  String? get id => uri.pathSegments.length == 3 ? uri.pathSegments.last : null;
  PermissionProfile? get selected => data?.profiles[id];
  EditorTarget? get target {
    if (!manage) return null;
    final modal = uri.queryParameters['modal'];
    if (modal == 'create') return (action: ProfileAction.create, profile: null);
    final profile = data?.profiles[uri.queryParameters['modalTarget']];
    if (profile == null) return null;
    return switch (modal) {
      'edit' => (action: ProfileAction.edit, profile: profile),
      'delete' => (action: ProfileAction.delete, profile: profile),
      _ => null,
    };
  }

  @override
  Future<PermissionCatalog> read(LevitTaskContext task) => api.load();

  List<PermissionProfile> get matches {
    final all = data?.profiles.values ?? const <PermissionProfile>[];
    final keyword = _draft.value.toLowerCase();
    return all
        .where(
          (row) =>
              row.name.toLowerCase().contains(keyword) ||
              row.description.toLowerCase().contains(keyword),
        )
        .toList();
  }

  List<List<Object>> get exportRows => [
    ['name', 'permissions', 'boundStaff'],
    for (final row in matches)
      [row.name, row.permissions.length, data!.bound(row.id)],
  ];
  void export() {
    if (!current || data == null) return;
    try {
      downloadCsv('permission-profiles.csv', exportRows);
      _notice.value = ProfileNotice.exported;
    } catch (_) {
      _notice.value = ProfileNotice.exportFailed;
    }
  }

  @override
  void onInit() {
    super.onInit();
    _draft.value = query;
    String? previous = id;
    EditorTarget? oldTarget;
    LxWorker.onChangeDistinct(
      lxComputed(() => (uri, data), isSensitive: true),
      (_) {
        if (!current || data == null) return;
        cancelTimer('query');
        _draft.value = query;
        if (field.text.trim() != query) field.text = query;
        final before = previous;
        final now = id;
        final prior = oldTarget;
        previous = now;
        oldTarget = target;
        final address = uri;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!current || uri != address || data == null || accountOpen) return;
          if (id != null && selected == null) {
            // A successful delete has already started the return to the list.
            if (notice == ProfileNotice.deleted) return;
            _notice.value = ProfileNotice.missing;
            back();
            return;
          }
          final modal = uri.queryParameters['modal'];
          if (ProfileAction.values.any((a) => a.name == modal)) {
            if (target == null) {
              dismiss();
              return;
            }
            if (modal == 'create' &&
                uri.queryParameters.containsKey('modalTarget')) {
              router.replaceQuery(_address(id, action: ProfileAction.create));
            }
          }
          if (target != null) return;
          if (selected != null) {
            detailFocus.requestFocus();
            return;
          }
          final restore = _rowFocus[before ?? prior?.profile?.id];
          if (restore?.context != null) {
            restore!.requestFocus();
          } else if (prior != null && createFocus.context != null) {
            createFocus.requestFocus();
          }
        });
      },
    );
  }

  Uri _address(String? selected, {ProfileAction? action, String? targetId}) =>
      Uri(
        pathSegments: ['', 'configuration', 'permission-profiles', ?selected],
        queryParameters: {
          for (final e in uri.queryParametersAll.entries)
            if (!modalKeys.contains(e.key) && e.key != 'q') e.key: e.value,
          if (_draft.value.isNotEmpty) 'q': _draft.value,
          if (action != null) 'modal': action.name,
          'modalTarget': ?targetId,
        },
      );
  void search(String text) {
    _draft.value = text.trim();
    _notice.value = null;
    if (_draft.value.isEmpty) return submit(text);
    debounce('query', const Duration(milliseconds: 250), () => submit(text));
  }

  void submit(String text) {
    cancelTimer('query');
    if (!current || id != null || target != null) return;
    _draft.value = text.trim();
    if (_draft.value != query) router.replaceQuery(_address(null));
  }

  void inspect(PermissionProfile profile) {
    if (!current) return;
    cancelTimer('query');
    _notice.value = null;
    router.open(_address(profile.id));
  }

  void back() => router.replace(_address(null).toString());
  void edit(ProfileAction action, [PermissionProfile? profile]) {
    if (!manage || action != ProfileAction.create && profile == null) return;
    cancelTimer('query');
    _notice.value = null;
    router.open(_address(id, action: action, targetId: profile?.id));
  }

  void dismiss() => router.replaceQuery(_address(id));
  void complete(PermissionProfile saved) {
    if (!manage || data == null) return;
    publish(data!.saved(saved));
    _notice.value = ProfileNotice.saved;
    dismiss();
  }

  void deleted(String profileId) {
    if (!manage || data == null) return;
    final chooseList = id == profileId;
    publish(data!.removed(profileId));
    _notice.value = ProfileNotice.deleted;
    if (chooseList) {
      back();
    } else {
      dismiss();
    }
  }
}
