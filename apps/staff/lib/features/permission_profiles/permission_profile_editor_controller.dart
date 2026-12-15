import 'dart:convert';
import 'dart:math';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart' show Json;
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'permission_labels.dart';
import 'permission_profile_service.dart';
import 'permission_profiles_controller.dart';

enum ProfileFailure { denied, invalid, unavailable }

class PermissionProfileEditorController extends LevitController
    with LevitTasksMixin {
  PermissionProfileEditorController(this.page, this.target, this.confirm);
  final PermissionProfilesController page;
  final EditorTarget target;
  final Future<bool> Function(BuildContext) confirm;
  bool get editing => target.action == ProfileAction.edit;
  bool get deleting => target.action == ProfileAction.delete;
  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      page.manage &&
      page.target == target;
  late final String id = target.profile?.id ?? _freshId();
  static String _freshId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    return [
      for (final (i, b) in bytes.indexed)
        '${const [4, 6, 8, 10].contains(i) ? '-' : ''}${b.toRadixString(16).padLeft(2, '0')}',
    ].join();
  }

  late final name = own(TextEditingController(text: target.profile?.name));
  late final shortName = own(
    TextEditingController(text: target.profile?.shortName),
  );
  late final description = own(
    TextEditingController(text: target.profile?.description),
  );
  late final search = own(TextEditingController());
  late final nameFocus = own(FocusNode());
  late final shortFocus = own(FocusNode());
  late final reportFocus = own(FocusNode(skipTraversal: true));
  final _filter = LxVar('', isSensitive: true);
  late final _selected = own(
    LxVar<List<String>>(
      target.profile?.permissions ?? const [],
      isSensitive: true,
    ),
  );
  final _busy = LxVar(false);
  final _failure = LxVar<ProfileFailure?>(null);
  final _invalid = LxVar<String?>(null);
  final _impact = LxVar<Impact?>(null, isSensitive: true);
  String _suggestion = '';
  String? _reviewed;
  bool _complete = false;
  int _revision = 0;
  int get bound => page.data?.bound(id) ?? 0;
  List<String> get selected => _selected.value;
  bool get busy => _busy.value;
  bool get filtered => _filter.value.isNotEmpty;
  String? get invalid => _invalid.value;
  ProfileFailure? get failure => _failure.value;
  Impact? get impact => _impact.value;
  bool get needsReview => editing && impact == null;
  Json get _input => {
    'id': id,
    'name': name.text.trim(),
    'shortName': shortName.text.trim(),
    'description': description.text.trim().isEmpty
        ? null
        : description.text.trim(),
    'permissions': selected,
  };
  bool get dirty =>
      !deleting &&
      (name.text != (target.profile?.name ?? '') ||
          shortName.text != (target.profile?.shortName ?? '') ||
          description.text != (target.profile?.description ?? '') ||
          !listEquals(
            selected,
            target.profile?.permissions ?? const <String>[],
          ));

  @override
  void onInit() {
    super.onInit();
    own(page.router.guardExit(_guard));
  }

  Future<bool> _guard(Uri next) async {
    if (!current || _complete || next == page.uri) return true;
    if (busy) return false;
    if (!dirty) return true;
    final context = page
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && current && !busy;
  }

  void cancel() {
    if (current && !busy) page.dismiss();
  }

  void filter(String value) => _filter.value = value.trim().toLowerCase();
  void clear() {
    search.clear();
    filter('');
  }

  PermissionGroups options(PermissionLabels labels) {
    final catalog = page.data!;
    final q = _filter.value;
    return catalog.groups(
      catalog.options.values
          .where(
            (o) =>
                o.assignable &&
                (q.isEmpty ||
                    labels.action(o.code).toLowerCase().contains(q) ||
                    labels.group(o.group).toLowerCase().contains(q) ||
                    o.code.toLowerCase().contains(q)),
          )
          .map((e) => e.code),
    );
  }

  void changed(String value) {
    _revision++;
    _failure.value = null;
    _invalid.value = null;
    _impact.value = null;
    _reviewed = null;
  }

  void rename(String value) {
    if (!editing) {
      final suggestion = value
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ')
          .characters
          .take(32)
          .toString()
          .trim();
      if (shortName.text.isEmpty || shortName.text == _suggestion) {
        shortName.text = suggestion;
      }
      _suggestion = suggestion;
    }
    changed(value);
  }

  void toggle(String code) {
    if (!current || busy || page.data?.options[code]?.assignable != true) {
      return;
    }
    _selected.value = List.unmodifiable(
      selected.contains(code)
          ? selected.where((p) => p != code)
          : [...selected, code],
    );
    changed(code);
  }

  Future<void> submit() async {
    if (!current || busy || _complete) return;
    if (!deleting) {
      if (name.text.trim().isEmpty) {
        _invalid.value = 'name';
        nameFocus.requestFocus();
        return;
      }
      if (shortName.text.trim().isEmpty ||
          shortName.text.trim().characters.length > 32) {
        _invalid.value = 'shortName';
        shortFocus.requestFocus();
        return;
      }
    }
    await runJoin<void>('profile', (task) async {
      if (!current || _complete) return;
      _busy.value = true;
      _failure.value = null;
      final snapshot = _input;
      final key = jsonEncode(snapshot);
      final version = _revision;
      bool valid() =>
          current &&
          !task.isCancelled &&
          _revision == version &&
          jsonEncode(_input) == key;
      try {
        if (deleting) {
          await page.api.delete(id);
          if (!valid()) return;
          _complete = true;
          page.deleted(id);
        } else if (editing && (_reviewed != key || impact == null)) {
          final report = await page.api.preview(snapshot);
          if (!valid()) return;
          _reviewed = key;
          _impact.value = report;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!current || impact == null) return;
            reportFocus.requestFocus();
            final ctx = reportFocus.context;
            if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .15);
          });
        } else {
          final saved = await page.api.save(snapshot);
          if (!valid()) return;
          _complete = true;
          page.complete(saved);
        }
      } catch (e) {
        if (valid()) {
          _impact.value = null;
          _reviewed = null;
          _failure.value = switch (e) {
            ApiError(status: 401 || 403) => ProfileFailure.denied,
            ApiError(status: 400 || 409 || 422) => ProfileFailure.invalid,
            _ => ProfileFailure.unavailable,
          };
        }
      } finally {
        if (!isClosed && !isClosing) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}
