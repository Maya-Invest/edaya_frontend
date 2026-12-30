import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import 'home_tasks.dart';

/// One thing left to finish; a tap goes straight to where it is done.
class HomeTaskRow extends StatelessWidget {
  const HomeTaskRow({
    super.key,
    required this.task,
    required this.now,
    required this.schoolTime,
    this.named = true,
  });

  final HomeTask task;
  final DateTime now;
  final DateTime Function(DateTime) schoolTime;

  /// Whether to name the class, which a class page already does.
  final bool named;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final n = task.count;
    final (icon, color, title) = switch (task.kind) {
      HomeTaskKind.register => (
        Icons.fact_check_outlined,
        colors.danger,
        words(context, 'Appel du jour à faire', 'Daily register to take'),
      ),
      HomeTaskKind.roll => (
        Icons.how_to_reg_outlined,
        colors.danger,
        n == 1
            ? words(context, 'Appel à terminer', 'Roll to finish')
            : words(context, '$n appels à terminer', '$n rolls to finish'),
      ),
      HomeTaskKind.logbook => (
        Icons.menu_book_outlined,
        colors.warn,
        n == 1
            ? words(context, 'Cahier de texte à remplir', 'Logbook to fill in')
            : words(
                context,
                '$n cahiers de texte à remplir',
                '$n logbooks to fill in',
              ),
      ),
      HomeTaskKind.marks => (
        Icons.edit_note,
        colors.warn,
        n == 1
            ? words(context, 'Notes à soumettre', 'Marks to submit')
            : words(
                context,
                '$n évaluations à noter',
                '$n assessments to mark',
              ),
      ),
      HomeTaskKind.reports => (
        Icons.rate_review_outlined,
        colors.info,
        words(
          context,
          n == 1
              ? '1 appréciation de bulletin à écrire'
              : '$n appréciations de bulletin à écrire',
          n == 1 ? '1 report comment to write' : '$n report comments to write',
        ),
      ),
    };
    final lesson = task.lesson?.session;
    final start = lesson == null ? null : schoolTime(lesson.startsAt);
    final detail = [
      if (named) task.classes.join(', '),
      if (start != null)
        '${distanceText(context, start, now)}, ${clockText(context, start)}',
      ?task.title,
    ].join(' · ');
    return MobileRow(
      key: ValueKey('task-${task.route}'),
      icon: icon,
      iconColor: color,
      title: title,
      subtitle: detail.isEmpty ? null : detail,
      onTap: () => openForClass(context, task.assignmentId, task.route),
    );
  }
}
