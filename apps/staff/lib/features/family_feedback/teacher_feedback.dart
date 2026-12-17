import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/teachers/teacher_profile_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'campaigns_page.dart';
import 'campaigns_controller.dart';
import 'teacher_feedback_controller.dart';

class TeacherFeedback extends LScopedView<TeacherFeedbackController> {
  const TeacherFeedback({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherFeedbackController>(
        () => TeacherFeedbackController(scope.find<TeacherProfileController>()),
      );
  @override
  Widget buildView(BuildContext context, TeacherFeedbackController controller) {
    final c = controller, l = context.labels;
    return result(
      context,
      c,
      (items) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskCollectionToolbar(
            summary: context.labels.resultCount(items.length),
          ),
          if (items.isEmpty)
            Text(
              context.t(
                'Aucun retour des familles cette année.',
                'No family feedback this year.',
              ),
            ),
          for (final row in items)
            InkWell(
              onTap: () => c.open(row),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Desk.related,
                children: [
                  Text(row['campaignTitle'], style: context.type.titleMedium),
                  DeskGroup([
                    campaignBadge(context, row['campaignStatus']),
                    Text("${row['className']} · ${row['subjectName']}"),
                    Text(progress(row)),
                  ]),
                  if (row['opensAt'] != null && row['closesAt'] != null)
                    Text(
                      "${l.timestamp(row['opensAt'])} – ${l.timestamp(row['closesAt'])}",
                    )
                  else if (row['publishedAt'] != null)
                    Text(
                      '${l.feedback('publishedAt')} · ${l.timestamp(row['publishedAt'])}',
                    )
                  else if (row['opensAt'] != null)
                    Text(
                      '${l.feedback('opensAt')} · ${l.timestamp(row['opensAt'])}',
                    )
                  else if (row['closesAt'] != null)
                    Text(
                      '${l.feedback('closesAt')} · ${l.timestamp(row['closesAt'])}',
                    ),
                  if (publishedTarget(row) && row['overallSuppressed'] == true)
                    Text(
                      context.t(
                        'Résultats masqués pour préserver la confidentialité.',
                        'Results withheld to protect confidentiality.',
                      ),
                    ),
                  if (publishedTheme(row) case final summary?) Text(summary),
                  const Divider(height: 1),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
