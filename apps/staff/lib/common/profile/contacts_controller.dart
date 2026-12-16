import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/router/destination.dart';

class ContactsController extends ReadController<List<Json>> {
  ContactsController(this.profile) : super(profile.session, profile.work);
  final ProfileController profile;
  String get id => profile.id;
  @override
  bool get canLoad => profile.showContacts;
  void openGuardian(Json person) {
    if (!current ||
        !canLoad ||
        !profile.current ||
        profile.directory.selected != id) {
      return;
    }
    final directory = profile.directory;
    directory.shell.router.openRelated(
      Uri(path: Destination.guardians.detail(person['id'])),
      from: directory.query.address(id: id),
    );
  }

  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final data = await work.client.getStudentContacts({
      'studentId': id,
    }, abortTrigger: task.cancelled);
    final related = rows(data['links'])
        .where((link) => link['studentId'] == id)
        .where(
          (link) =>
              link['schoolId'] == null || link['schoolId'] == work.schoolId,
        );
    final links = {for (final link in related) link['guardianId']: link};
    return rows(data['guardians'])
        .where(
          (person) =>
              links.containsKey(person['id']) &&
              person['schoolId'] == work.schoolId,
        )
        .map((person) => {...person, 'relationshipLink': links[person['id']]})
        .toList();
  }
}
