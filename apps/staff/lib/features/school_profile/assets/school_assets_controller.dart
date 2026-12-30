import 'dart:async';
import 'dart:typed_data';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'asset_picker_stub.dart'
    if (dart.library.js_interop) 'asset_picker_web.dart';
import 'school_asset_service.dart';

typedef AssetDetails = ({
  SchoolAsset kind,
  String? preview,
  bool present,
  bool published,
});

class SchoolAssetsController extends LevitController with LevitTasksMixin {
  SchoolAssetsController(
    this.work,
    this.session,
    this.editing,
    this.save,
    this.refresh,
    this.onBusy, {
    this.pick = pickSchoolImage,
  });
  final Workspace work;
  final StaffSession session;
  final bool editing;
  final Future<bool> Function(Json) save;
  final Future<void> Function() refresh;
  final void Function(bool) onBusy;
  final Future<AssetFile?> Function() pick;
  late final service = SchoolAssetService(
    work,
    session,
    () => !isClosed && scope?.isClosing != true,
  );
  final _active = LxVar<SchoolAsset?>(null);
  final _issue = LxVar<(SchoolAsset, AssetIssue)?>(null);
  final _saved = LxVar<SchoolAsset?>(null);
  SchoolAsset? get active => _active.value;
  AssetIssue? get issue => _issue.value?.$2;
  AssetIssue? issueFor(SchoolAsset asset) =>
      _issue.value?.$1 == asset ? issue : null;
  SchoolAsset? get saved => _saved.value;
  bool get busy => active != null;
  bool get editable => editing && service.manage;
  bool _allowed(Json school) =>
      editable && !busy && school['id'] == work.schoolId;

  Set<String> _published(Json school) => {
    for (final value in (school['publicBrandingPurposes'] as List? ?? const []))
      if (value == 'school.logo' || value == 'school.crest') value as String,
  };

  List<AssetDetails> details(Json school) {
    if (!service.current || school['id'] != work.schoolId) return [];
    final visible = _published(school);
    return SchoolAsset.values.map((kind) {
      final id = school[kind.slot] as String?;
      final present = id != null && id.isNotEmpty;
      final published = present && visible.contains(kind.purpose);
      return (
        kind: kind,
        preview: present && (published || service.manage) ? id : null,
        present: present,
        published: published,
      );
    }).toList();
  }

  Future<void> _act(
    Json school,
    SchoolAsset kind,
    Future<bool> Function() execute, {
    bool reload = true,
  }) async {
    if (!_allowed(school)) return;
    await runJoin<void>('school-asset', (task) async {
      if (!_allowed(school)) return;
      _active.value = kind;
      _issue.value = null;
      _saved.value = null;
      onBusy(true);
      var committed = false;
      try {
        committed = await execute();
        if (!committed || task.isCancelled || !service.current) return;
        if (reload) await refresh();
        if (service.current && !task.isCancelled) _saved.value = kind;
      } catch (error) {
        if (service.current && !task.isCancelled) {
          _issue.value = (
            kind,
            committed
                ? AssetIssue.refresh
                : error is AssetIssue
                ? error
                : AssetIssue.unavailable,
          );
        }
      } finally {
        if (service.current) {
          _active.value = null;
          onBusy(false);
        }
      }
    }, metadata: privateTask);
  }

  Future<void> upload(Json school, SchoolAsset asset) =>
      _act(school, asset, () async {
        final file = await pick();
        if (file == null || !service.manage) return false;
        await service.upload(asset, file);
        return true;
      });

  Future<void> remove(
    Json school,
    SchoolAsset asset,
    Future<bool> Function() confirm,
  ) async {
    if (!_allowed(school) || school[asset.slot] == null || !await confirm()) {
      return;
    }
    await _act(school, asset, () async {
      await service.remove(asset);
      return true;
    });
  }

  Future<void> publish(Json school, SchoolAsset asset, bool value) async {
    if (!_allowed(school) ||
        !asset.publishable ||
        (school[asset.slot] as String?)?.isNotEmpty != true) {
      return;
    }
    final visible = _published(school);
    if (visible.contains(asset.purpose) == value) return;
    value ? visible.add(asset.purpose) : visible.remove(asset.purpose);
    await _act(school, asset, () async {
      if (!await save({'publicBrandingPurposes': visible.toList()})) {
        throw AssetIssue.unavailable;
      }
      return true;
    }, reload: false);
  }
}

class AssetPreviewController extends LevitController {
  AssetPreviewController(this.asset, this.service);
  final String asset;
  final SchoolAssetService service;

  // The asset ID is a scope argument. An old preview must never become
  // the next asset's image, including during a failed refresh.
  late final _image = lxAsyncComputed<Uint8List>(
    () => service.preview(asset),
    emitWaitingOnRecompute: true,
    isSensitive: true,
  );

  Uint8List? get image => service.current ? _image.value.valueOrNull : null;
  bool get loading => service.current && _image.value.isWaiting;
  void load() {
    if (!isClosed && service.current) _image.refresh();
  }
}
