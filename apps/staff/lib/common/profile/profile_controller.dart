import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter/widgets.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/common/copy.dart';

class ProfileController extends ReadController<Json> {
  ProfileController(this.directory, this.kind, this.id)
    : super(directory.session, directory.work);

  final DirectoryController directory;
  final Destination kind;
  final String id;
  late final closeFocus = own(FocusNode(debugLabel: 'Close inspection'));

  @override
  void onInit() {
    super.onInit();
    // Give the excluded grid a frame to release keyboard focus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!current || directory.selected != id) return;
      final context = closeFocus.context;
      if (context != null && ModalRoute.isCurrentOf(context) == true) {
        closeFocus.requestFocus();
      }
    });
  }

  // The source link may not exist until this authorized record has loaded.
  // Only restore it if the user has not moved to another control meanwhile.
  late final _sourceLink = own(FocusNode(debugLabel: 'Linked person'));
  bool _restored = false;
  FocusNode? linkFocus(String linkedId) {
    if (directory.shell.router.returnedPerson != linkedId) return null;
    if (!_restored) {
      _restored = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!current || !closeFocus.hasFocus) return;
        final context = _sourceLink.context;
        if (context == null || !_sourceLink.canRequestFocus) return;
        _sourceLink.requestFocus();
        Scrollable.ensureVisible(context, alignment: .5);
      });
    }
    return _sourceLink;
  }

  bool get hasOrigin => directory.shell.route.from != null;
  void back() {
    final origin = directory.shell.route.from;
    if (current && origin != null) directory.shell.router.open(origin);
  }

  bool get showContacts =>
      kind == Destination.students &&
      data != null &&
      work.forStudent('PARENT_READ', id, data!['classId']);

  ({Map<String, String> visible, List<String> missing}) details(
    Json person,
    StaffLabels copy,
  ) {
    final t = copy.t;
    final student = kind == Destination.students;
    final facts = <String, String?>{
      t('Identifiant', 'Identifier'): person['identifier'],
      if (student) ...{
        t('Identifiant global', 'Global identifier'):
            person['globalIdentifier'],
        t('Classe', 'Class'): directory.classes[person['classId']],

        t('Date de naissance', 'Date of birth'): person['birthDate']
            ?.split('T')
            .first,
        t('Lieu de naissance', 'Place of birth'): person['placeOfBirth'],
        t('Nationalité', 'Nationality'): person['nationality'],
      } else ...{
        if (kind == Destination.staff)
          t('Fonction', 'Role'): copy.roleName(person['profileRole']),
        t('Téléphone', 'Phone'): person['phone'],
      },
      t('Courriel', 'Email'): person['email'],
    };

    final visible = <String, String>{};
    final missing = <String>[];
    for (final entry in facts.entries) {
      final value = entry.value;
      if (value == null || value.trim().isEmpty) {
        missing.add(entry.key);
      } else {
        visible[entry.key] = value;
      }
    }
    return (visible: visible, missing: missing);
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final api = work.client;
    final Json record;
    switch (kind) {
      case Destination.students:
        final data = await api.getStudentProfile({
          'studentId': id,
        }, abortTrigger: task.cancelled);
        final profile = data['profile'];
        if (profile == null) throw ApiError(404, null);
        record = {...profile['student'] as Json, 'classId': profile['classId']};
      case Destination.guardians:
        final data = await api.getGuardianProfile({
          'guardianId': id,
        }, abortTrigger: task.cancelled);
        record = data['guardian'] as Json;
      case Destination.teachers:
        record = await api.teachers.get(id);
      case Destination.staff:
        final data = await api.getStaffProfile({
          'staffId': id,
          'schoolId': work.schoolId,
        }, abortTrigger: task.cancelled);
        record = data['profile']['staff'] as Json;
      case Destination.dashboard:
        throw StateError('Unexpected profile');
    }
    if (record['id'] != id || record['schoolId'] != work.schoolId) {
      throw ApiError(403, null);
    }
    return record;
  }
}
