import 'dart:async';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'reference_catalog_controller.dart';
import 'reference_catalog_service.dart';

enum CatalogFailure { denied, invalid, inUse, conflict, unavailable }

class CatalogEditorController extends LevitController with LevitTasksMixin {
  CatalogEditorController(this.page, this.target, this.confirmDiscard);
  final ReferenceCatalogController page;
  final CatalogTarget target;
  final Future<bool> Function(BuildContext) confirmDiscard;
  bool get deleting => target.action == CatalogAction.delete;
  bool get creating => target.action == CatalogAction.create;
  bool get hasStatus => !page.kind.categories;
  bool get _current =>
      !isClosed &&
      !isClosing &&
      page.current &&
      page.shell.route.milestone?.id == page.kind.id &&
      page.target == target;

  late final focus = own(
    FocusScopeNode(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop),
  );
  late final name = own(TextEditingController(text: target.entry?.name));
  late final shortName = own(
    TextEditingController(text: target.entry?.shortName),
  );
  late final _active = own(LxVar(target.entry?.active ?? true));
  late final _valid = own(LxVar(name.text.trim().isNotEmpty));
  final _failure = LxVar<CatalogFailure?>(null);
  final _saving = LxVar(false);
  final _tooLong = LxVar(false);
  bool get tooLong => _tooLong.value;
  bool get saving => _saving.value;
  bool get active => _active.value;
  CatalogFailure? get failure => _failure.value;
  bool get ready =>
      !saving && (deleting || _valid.value && !tooLong) && _current;
  bool _done = false;
  String _suggestion = '';
  late final _id = target.entry?.id ?? newUuid();

  @override
  void onInit() {
    super.onInit();
    own(page.shell.router.guardExit(_guard));
    own(page.focusPrevious);
  }

  Future<bool> _guard(Uri next) async {
    final router = page.shell.router;
    if (_done || !_current || next == router.address) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null &&
        await confirmDiscard(context) &&
        _current &&
        !saving;
  }

  bool get dirty =>
      !deleting &&
      (name.text != (target.entry?.name ?? '') ||
          shortName.text != (target.entry?.shortName ?? '') ||
          active != (target.entry?.active ?? true));

  void updateName(String text) {
    _valid.value = text.trim().isNotEmpty;
    _failure.value = null;
    if (!creating) return;
    final suggestion = suggestShortName(text);
    if (shortName.text.isEmpty || shortName.text == _suggestion) {
      shortName.text = suggestion;
      _tooLong.value = false;
    }
    _suggestion = suggestion;
  }

  void updateShortName(String value) {
    _failure.value = null;
    _tooLong.value =
        value.trim().replaceAll(RegExp(r'\s+'), ' ').characters.length > 32;
  }

  void changeStatus(bool? value) {
    if (!saving && value != null && hasStatus) _active.value = value;
  }

  void close() {
    if (!saving && _current) page.dismiss();
  }

  Future<void> submit({VoidCallback? acknowledge}) async {
    if (!ready || _done) return;
    final entry = CatalogEntry(
      _id,
      name.text.trim(),
      shortName.text.trim(),
      active,
    );
    if (!deleting && entry.name.isEmpty) return;
    _saving.value = true;
    _failure.value = null;
    await runJoin<void>('mutate', (task) async {
      try {
        final response = await (deleting
            ? page.api.delete(_id)
            : page.api.save(entry));
        if (!_current || task.isCancelled) return;
        if ((response['schoolId'] != null &&
                response['schoolId'] != page.work.schoolId) ||
            (response['id'] != null && response['id'] != _id)) {
          throw const FormatException('Mismatched catalog response');
        }
        _done = true;
        page.committed();
        if (page.kind.categories) acknowledge?.call();
      } catch (error) {
        if (!_current || task.isCancelled) return;
        _failure.value = switch (error) {
          ApiError(status: 401 || 403) => CatalogFailure.denied,
          ApiError(
            status: 409,
            body: {
              'code':
                  'DISCIPLINE_IN_USE' ||
                  'PLACEMENT_STATUS_IN_USE' ||
                  'STAFF_ROLE_IN_USE' ||
                  'SUBJECT_CATEGORY_IN_USE',
            },
          ) =>
            CatalogFailure.inUse,
          ApiError(status: 409 || 404) => CatalogFailure.conflict,
          ApiError(status: 400 || 422) => CatalogFailure.invalid,
          _ => CatalogFailure.unavailable,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(page.session.restore());
        }
      } finally {
        if (!isClosed && !isClosing) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
