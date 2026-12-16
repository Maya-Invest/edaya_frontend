import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/person_photos.dart';

typedef DeliveryContact = ({String? email, String? phone});

enum NotificationLocale {
  school(null),
  french('fr'),
  english('en');

  const NotificationLocale(this.code);
  final String? code;
}

enum Department { leadership, studentLife, administration, science }

class AccountStaff {
  AccountStaff.fromRecord(Json record, Workspace work)
    : displayName = name(record).isEmpty
          ? work.account.name ?? work.account.email
          : name(record),
      subject = record['subjectId'],
      role =
          record['subjectId'] != null &&
              record['subjectId'] == work.catalog['school']?['ownerSubjectId']
          ? 'owner'
          : _optional(record['profileRole']) ?? 'staff',
      defaultEmail =
          _optional(work.account.email) ?? _optional(record['email']),
      loginEmail = work.account.email.trim().isNotEmpty,
      contact = (
        email: _optional(record['notificationEmail']),
        phone: _optional(record['notificationPhone']),
      ),
      photoUrl = _optional(record['photoUrl']);

  final String displayName, role;
  final String? subject, defaultEmail, photoUrl;
  final bool loginEmail;
  final DeliveryContact contact;
  bool get linked => subject?.isNotEmpty == true;
  Department get department => switch (role) {
    'owner' ||
    'directeur' ||
    'deputy_director' ||
    'studies_director' => Department.leadership,
    'educateur' || 'cpe' => Department.studentLife,
    'staff' ||
    'secretary' ||
    'it_admin' ||
    'accountant' => Department.administration,
    _ => Department.science,
  };
  String get initials => displayName
      .trim()
      .split(RegExp(r'\s+'))
      .where((v) => v.isNotEmpty)
      .take(2)
      .map((v) => String.fromCharCode(v.runes.first))
      .join()
      .toUpperCase();
}

String? _optional(String? text) =>
    text == null || text.trim().isEmpty ? null : text.trim();

class AccountProfileService {
  AccountProfileService(this.work, this.auth, this._active);
  final Workspace work;
  final AuthClient auth;
  final bool Function() _active;
  String get actor => work.member.actor;
  bool get canEditPhoto =>
      work.scopes('STAFF_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;
  SchoolClient get _client => work.client;

  void _check({bool photo = false}) {
    if (!_active() ||
        work.grants.actorId != actor ||
        work.grants.schoolId != work.schoolId ||
        work.grants.kind != 'staff' ||
        !work.can('WORKSPACE_ACCESS') ||
        (photo && !canEditPhoto)) {
      throw ApiError(403, null);
    }
  }

  AccountStaff _staff(Json row, {String? subject}) {
    _check();
    if (row['id'] != actor ||
        row['schoolId'] != work.schoolId ||
        row['isActive'] == false ||
        row['accountKind'] != 'human' ||
        (subject != null && row['subjectId'] != subject)) {
      throw ApiError(403, null);
    }
    return AccountStaff.fromRecord(row, work);
  }

  Future<AccountStaff> load({Json? cached}) async {
    _check();
    return _staff(cached ?? await _client.staffMembers.get(actor));
  }

  Future<void> _verifyAccount() async {
    _check();
    final result = await auth.getSession();
    _check();
    if (result.error != null) throw result.error!;
    if (result.data?.user.id != work.account.id ||
        result.data?.session.userId != work.account.id) {
      throw ApiError(401, null);
    }
  }

  Future<NotificationLocale> language({NotificationLocale? save}) async {
    await _verifyAccount();
    _check();
    final result = save == null
        ? await auth.notificationLanguage()
        : await auth.selectNotificationLanguage(save.code);
    _check();
    if (result.error != null) throw result.error!;
    return NotificationLocale.values.singleWhere(
      (item) => item.code == result.data,
    );
  }

  Future<AccountStaff> saveContact(
    AccountStaff staff,
    DeliveryContact value,
  ) async {
    if (!staff.linked) throw ApiError(403, null);
    await _verifyAccount();
    _check();
    return _staff(
      await _client.updateNotificationContact({
        'notificationEmail': value.email,
        'notificationPhone': value.phone,
      }),
      subject: staff.subject,
    );
  }

  PersonPhotos _photos({bool writing = false}) =>
      PersonPhotos(work, auth, 'staff', actor, () => _check(photo: writing));
  Future<Uint8List?> photo(AccountStaff staff) =>
      _photos().photo(staff.photoUrl);
  Future<int> photoLimit() => _photos(writing: true).photoLimit();
  Future<AccountStaff> savePhoto(AccountStaff staff, Uint8List bytes) async {
    _check(photo: true);
    if (!staff.linked) throw ApiError(403, null);
    await _verifyAccount();
    final path = await _photos(writing: true).savePhoto(bytes);
    return _staff(
      await _client.updateStaffMemberProfile({
        'staffId': actor,
        'photoUrl': path,
      }),
      subject: staff.subject,
    );
  }
}
