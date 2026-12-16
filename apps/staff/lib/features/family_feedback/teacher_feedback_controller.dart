import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/teachers/teacher_profile_controller.dart';

bool publishedTarget(Json row) =>
    const {'published', 'archived'}.contains(row['campaignStatus']) &&
    row['publishedAt'] != null &&
    row['overallSuppressed'] != null;

String? publishedTheme(Json row) =>
    publishedTarget(row) && row['overallSuppressed'] == false
    ? row['themes']
    : null;

class TeacherFeedbackController extends ReadController<List<Json>> {
  TeacherFeedbackController(this.teacher)
    : super(teacher.session, teacher.work);
  final TeacherProfileController teacher;
  @override
  bool get canLoad =>
      teacher.permitted &&
      teacher.tab == 'family-feedback' &&
      work.can('FAMILY_FEEDBACK_CAMPAIGN_READ');
  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final response = await work.client.getStaffFeedbackTeacherTargets({
      'teacherId': teacher.id,
      'academicYearId': work.yearId,
    }, abortTrigger: task.cancelled);
    return rows(response['items'])
        .where(
          (r) =>
              r['academicYearId'] == work.yearId &&
              (r['teacherId'] == null || r['teacherId'] == teacher.id),
        )
        .toList();
  }

  void open(Json row) {
    if (current && canLoad) {
      teacher.page.shell.router.openRelated(
        Uri(
          pathSegments: [
            '',
            'school',
            'family-feedback',
            row['campaignId'],
            'setup',
          ],
        ),
      );
    }
  }
}
