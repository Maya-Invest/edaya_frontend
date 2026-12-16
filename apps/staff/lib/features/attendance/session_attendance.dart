import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';
import 'register.dart';
import 'session_attendance_controller.dart';

class SessionAttendance extends LScopedView<SessionAttendanceController> {
  const SessionAttendance({
    super.key,
    required this.classId,
    required this.sessionId,
    this.lesson,
  });
  final String classId, sessionId;
  final Json? lesson;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<SessionAttendanceController>(
        () => SessionAttendanceController(
          scope.find<AppShellController>(),
          classId,
          sessionId,
          lesson,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    SessionAttendanceController controller,
  ) => result(
    context,
    controller,
    (mode) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (mode == 'daily')
          DeskGroup([
            Text(
              context.t(
                'Cette classe fait un appel par jour.',
                'This class takes attendance once per day.',
              ),
            ),
            OutlinedButton(
              onPressed: controller.daily,
              child: Text(context.t('Appel quotidien', 'Daily attendance')),
            ),
          ]),
        AttendanceRegister(
          Occurrence.lesson(controller.group, controller.id),
          key: ValueKey((controller.group, controller.id)),
          writable: mode == 'session',
          writer: controller.writer,
        ),
      ],
    ),
  );
}
