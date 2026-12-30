import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'subject_logbook_controller.dart';

class SubjectLogbookPage extends StatelessWidget {
  const SubjectLogbookPage({
    super.key,
    required this.subject,
    this.byId = false,
  });

  final String subject;
  final bool byId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveSubjectLogbookPage(
        key: ValueKey((subject, byId)),
        subject: subject,
        byId: byId,
      );
    }
    return _MockSubjectLogbookPage(subject: subject);
  }
}

class _MockSubjectLogbookPage extends LScopedView<StoreBoundController> {
  const _MockSubjectLogbookPage({required this.subject});

  final String subject;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final resolvedSubject = MockStore.subjectFromRouteParam(subject);
    final entries = controller.store.logbookForSubject(resolvedSubject);
    return PrototypeDetailScaffold(
      fallbackRoute: '/scolarite/progress',
      title: resolvedSubject,
      body: _Logbook(
        subject: resolvedSubject,
        entries: [
          for (final entry in entries)
            (date: entry.date, title: entry.chapter, lines: [entry.content]),
        ],
      ),
    );
  }
}

class _LiveSubjectLogbookPage extends LScopedView<SubjectLogbookController> {
  const _LiveSubjectLogbookPage({
    super.key,
    required this.subject,
    required this.byId,
  });

  final String subject;
  final bool byId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<SubjectLogbookController>(
      () => SubjectLogbookController(
        subject: subject,
        byId: byId,
        studentContext: scope.find<StudentContextController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SubjectLogbookController controller) {
    final entries = controller.entries.value;
    final title =
        controller.subjectLabel.value ?? (byId ? context.tr.logbook : subject);

    if (controller.loading.value) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/scolarite/progress',
        title: title,
        body: const MobilePage(children: [LinearProgressIndicator()]),
      );
    }

    // A failed read must not look like a logbook nobody has filled in.
    if (controller.errorMessage.value.isNotEmpty) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/scolarite/progress',
        title: title,
        body: MobilePage(
          onRefresh: controller.load,
          children: [
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: controller.errorMessage.value,
              action: context.tr.retry,
              onAction: controller.load,
            ),
          ],
        ),
      );
    }

    return PrototypeDetailScaffold(
      fallbackRoute: '/scolarite/progress',
      title: title,
      body: _Logbook(
        subject: title,
        entries: [
          for (final entry in entries)
            (
              date: entry.startsAt,
              // The page already names the subject: lead with the chapter.
              title: entry.matterSnapshots.isEmpty
                  ? entry.displayLabel
                  : entry.matterSnapshots.map((m) => m.matterName).join(', '),
              lines: [
                // The lesson's own title, unless it only repeats the subject.
                if (entry.matterSnapshots.isNotEmpty &&
                    entry.displayLabel != title)
                  entry.displayLabel,
                decodeStructuredSessionNote(entry.sessionNote).guardianText,
                for (final m in entry.matterSnapshots)
                  [
                    if (entry.matterSnapshots.length > 1) m.matterName,
                    if (m.completed == null)
                      context.tr.logbookReference
                    else if (m.completed!)
                      context.tr.logbookFinishedHere
                    else
                      context.tr.logbookCovered,
                    ?m.notes,
                  ].join(' · '),
              ],
            ),
        ],
      ),
    );
  }
}

/// What was done in class, latest first, by month.
class _Logbook extends StatelessWidget {
  const _Logbook({required this.subject, required this.entries});

  final String subject;
  final List<({DateTime date, String title, List<String> lines})> entries;

  @override
  Widget build(BuildContext context) {
    final rows = [...entries]..sort((a, b) => b.date.compareTo(a.date));
    final months =
        <DateTime, List<({DateTime date, String title, List<String> lines})>>{};
    for (final row in rows) {
      months
          .putIfAbsent(DateTime.utc(row.date.year, row.date.month), () => [])
          .add(row);
    }
    final text = Theme.of(context).textTheme;
    return MobilePage(
      top: MobileOnFrame(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: MobileDisplay(
            child: Text(
              subject,
              style: text.titleLarge?.copyWith(
                fontSize: MobileText.title,
                height: 1.2,
                color: MobileColors.of(context).onFrame,
              ),
            ),
          ),
        ),
      ),
      children: [
        if (rows.isEmpty)
          MobileNote(
            icon: Icons.menu_book_outlined,
            text: context.tr.noLogbookEntriesForThisSubject,
          ),
        for (final MapEntry(key: month, value: list) in months.entries) ...[
          MobileSectionTitle(
            title: toBeginningOfSentenceCase(
              DateFormat.yMMMM(context.localeTag).format(month),
            ),
          ),
          MobileRows(
            children: [
              for (final row in list)
                MobileRow(
                  leading: _DayBadge(row.date),
                  title: row.title,
                  subtitle: row.lines.where((l) => l.isNotEmpty).join('\n'),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

class _DayBadge extends StatelessWidget {
  const _DayBadge(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${date.day}',
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: MobileText.section,
              height: 1.1,
            ),
          ),
          Text(
            DateFormat.E(context.localeTag).format(date).replaceAll('.', ''),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
