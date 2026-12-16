import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/profile_photo.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/person_photos.dart';
import 'package:edaya_staff/services/photo_picker_stub.dart'
    if (dart.library.js_interop) 'package:edaya_staff/services/photo_picker_web.dart'
    as picker;
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// The directory profile owns its final command. Only Rust attachment paths
/// returned by the school photo service are passed to onSaved.
class PersonPortrait extends LScopedView<PersonPortraitController> {
  const PersonPortrait({
    super.key,
    required this.kind,
    required this.person,
    required this.permission,
    required this.onSaved,
  }) : relatedTo = null;
  const PersonPortrait.related({
    super.key,
    required this.kind,
    required this.person,
    required this.relatedTo,
  }) : permission = '',
       onSaved = null;
  final String? relatedTo;
  final String kind, permission;
  final Json person;
  final Future<void> Function(String)? onSaved;
  @override
  List<Object?> get args => [
    kind,
    person['id'],
    person['photoUrl'],
    permission,
    relatedTo,
  ];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<PersonPortraitController>(
        () => PersonPortraitController(scope.find<DirectoryController>(), this),
      );
  @override
  Widget buildView(BuildContext context, PersonPortraitController controller) {
    final c = controller;
    final t = context.t;
    final bytes = c.image;
    final turns = c.turns;
    final portrait = DeskGroup([
      if (bytes != null)
        ClipOval(
          child: RotatedBox(
            quarterTurns: turns,
            child: Image.memory(
              bytes,
              width: relatedTo == null ? 72 : 36,
              height: relatedTo == null ? 72 : 36,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          ),
        )
      else
        ExcludeSemantics(
          child: CircleAvatar(
            radius: relatedTo == null ? 24 : 18,
            backgroundColor: context.colors.selectionFill,
            foregroundColor: context.colors.selectionInk,
            child: Text(c.initials, style: context.type.bodySmall),
          ),
        ),
      if (c.busy)
        const SizedBox.square(
          dimension: Desk.icon,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      else if (c.dirty) ...[
        IconButton(
          tooltip: t('Pivoter', 'Rotate'),
          onPressed: c.rotate,
          icon: const Icon(Icons.rotate_right),
        ),
        TextButton(onPressed: c.cancel, child: Text(t('Annuler', 'Cancel'))),
        FilledButton(
          onPressed: c.save,
          child: Text(t('Enregistrer la photo', 'Save photo')),
        ),
      ] else if (c.canEdit)
        TextButton.icon(
          onPressed: c.pick,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(t('Photo', 'Photo')),
        ),
      if (c.failed)
        Text(
          t('Photo indisponible. Réessayez.', 'Photo unavailable. Try again.'),
          style: TextStyle(color: context.colors.error),
        ),
    ]);
    return c.dirty
        ? StaffDialog(onDismiss: c.cancel, scroll: true, child: portrait)
        : portrait;
  }
}

class PersonPortraitController extends LevitController {
  PersonPortraitController(this.directory, PersonPortrait target)
    : kind = target.kind,
      relatedTo = target.relatedTo,
      permission = target.permission,
      person = target.person,
      onSaved = target.onSaved;
  final DirectoryController directory;
  final Json person;
  final String kind, permission;
  final String? relatedTo;
  final Future<void> Function(String)? onSaved;
  String get initials => [person['firstName'], person['lastName']]
      .whereType<String>()
      .map((v) => v.trim().characters.take(1))
      .join()
      .toUpperCase();
  final _image = LxVar<Uint8List?>(null, isSensitive: true);
  final _preview = LxVar<Uint8List?>(null, isSensitive: true);
  final _busy = LxVar(false), _failed = LxVar(false);
  final _turns = LxVar(0);
  int get turns => _turns.value;
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get dirty => _preview.value != null;
  Uint8List? get image => _preview.value ?? _image.value;
  bool get current =>
      !isClosed &&
      directory.current &&
      directory.selected == (relatedTo ?? person['id']) &&
      person['schoolId'] == directory.work.schoolId;
  bool get canEdit =>
      current &&
      onSaved != null &&
      directory.work
          .scopes(permission)
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  PersonPhotos _service({bool writing = false}) => PersonPhotos(
    directory.work,
    directory.session.auth,
    kind,
    person['id'],
    () {
      if (!current || writing && !canEdit) throw ApiError(403, null);
    },
  );
  @override
  void onInit() {
    super.onInit();
    final router = directory.shell.router;
    own(
      router.guardExit((_) async {
        if (!current) return true;
        if (busy) return false;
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
            current &&
            !busy;
      }),
    );
    if (person['photoUrl'] != null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bytes = await _service().photo(person['photoUrl']);
      if (current) _image.value = bytes;
    } catch (_) {
      if (current && !dirty) _failed.value = true;
    }
  }

  Future<void> pick() async {
    if (!canEdit || busy || dirty) return;
    _failed.value = false;
    try {
      final bytes = await picker.pickPhoto();
      if (canEdit && bytes != null) _preview.value = bytes;
    } catch (_) {
      if (current) _failed.value = true;
    }
  }

  void rotate() => _turns.value = (turns + 1) % 4;
  void cancel() {
    _turns.value = 0;
    _preview.value = null;
    _failed.value = false;
  }

  Future<void> save() async {
    if (!canEdit || busy || !dirty) return;
    _busy.value = true;
    _failed.value = false;
    try {
      final service = _service(writing: true);
      final limit = await service.photoLimit();
      if (!canEdit) return;
      final jpeg = encodeProfilePhotoJpeg(
        _preview.value!,
        rotationTurns: turns,
        maxBytes: limit,
      );
      final path = await service.savePhoto(jpeg);
      if (!canEdit) return;
      await onSaved!(path);
      if (current) {
        _image.value = jpeg;
        cancel();
      }
    } catch (_) {
      if (current) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
