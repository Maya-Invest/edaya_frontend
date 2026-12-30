import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/words.dart';
import '../../design/components/action_bar.dart';
import '../../design/components/sheet_body.dart';
import '../../live/entity_queries.dart' show academicPeriodLabel;
import '../context/teacher_context_controller.dart';
import '../evaluations/live_evaluations_controller.dart';
import '../evaluations/period_averages.dart';
import 'live_report_cards_controller.dart';

/// Writes the comment on one pupil's report card, beside what it is about.
class ReportCardCommentPage
    extends LScopedView<LiveReportCardCommentController> {
  const ReportCardCommentPage({
    super.key,
    required this.classId,
    required this.periodId,
    required this.rosterId,
    this.subjectId,
    this.next = const [],
  });

  final String classId, periodId, rosterId;
  final String? subjectId;

  /// Pupils whose comment is still to write after this one.
  final List<String> next;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveReportCardCommentController>(
        () => LiveReportCardCommentController(
          classGroupId: classId,
          periodId: periodId,
          studentId: rosterId,
          subjectId: subjectId,
          homeroomOnly: subjectId == null,
          teacherContext: scope.find<TeacherContextController>(),
          session: scope.find<AppSessionController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
          outboxStore: scope.find<TeacherOutboxStore>(),
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    LiveReportCardCommentController controller,
  ) {
    final c = controller;
    final fields = c.fields.value;
    c.studentName.value;
    c.saveMessage.value;
    c.correctionRequired.value;
    if (fields.isEmpty) {
      return SheetBody(
        children: [
          if (c.isBusy.value && c.errorMessage.value.isEmpty)
            const Center(child: CircularProgressIndicator())
          else
            MobileNote(
              icon: Icons.rate_review_outlined,
              text: c.errorMessage.value.isEmpty
                  ? context.tr.noEditableFields
                  : c.errorMessage.value,
              action: c.errorMessage.value.isEmpty ? null : context.tr.retry,
              onAction: c.load,
            ),
        ],
      );
    }
    return _CommentForm(
      key: ValueKey([for (final f in fields) f.sectionId].join()),
      controller: c,
      report: subjectId == null ? c.report : null,
      period: context.levit
          .find<LiveEvaluationsController>()
          .periods
          .value
          .where((p) => p['id'] == periodId)
          .map(academicPeriodLabel)
          .firstOrNull,
      onNext: next.isEmpty
          ? null
          : () => context.replace(
              '/report-cards/${Uri.encodeComponent(classId)}/${Uri.encodeComponent(periodId)}/${Uri.encodeComponent(next.first)}',
              extra: next.sublist(1),
            ),
    );
  }
}

class _CommentForm extends StatefulWidget {
  const _CommentForm({
    super.key,
    required this.controller,
    required this.report,
    required this.period,
    required this.onNext,
  });

  final LiveReportCardCommentController controller;
  final Map<String, dynamic>? report;
  final String? period;
  final VoidCallback? onNext;

  @override
  State<_CommentForm> createState() => _CommentFormState();
}

class _CommentFormState extends ScopedEditorState<_CommentForm, String> {
  /// The reason given for changing a published comment.
  @override
  String createDraft() => '';
  final _reason = TextEditingController();
  late final _texts = {
    for (final field in widget.controller.fields.value)
      field.sectionId: TextEditingController(text: field.initialComment),
  };
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    for (final controller in _texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _comments => {
    for (final entry in _texts.entries) entry.key: entry.value.text,
  };

  Future<void> _save({bool next = false}) async {
    final correction = widget.controller.correctionRequired.value;
    setState(() => _busy = true);
    final saved = await widget.controller.save(
      _comments,
      correctionReason: correction ? draft.trim() : null,
    );
    if (!mounted || !editor.isCurrent) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          !saved
              ? context.tr.couldNotSaveChanges
              : correction
              ? context.tr.workflowCorrectionPending
              : context.tr.commentSaved,
        ),
      ),
    );
    if (saved && next) widget.onNext!();
  }

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final c = widget.controller;
    final tr = context.tr;
    final text = Theme.of(context).textTheme;
    final report = widget.report;
    final correction = c.correctionRequired.value;
    final readOnly = c.isReadOnly.value;
    final proposals = c.activeProposals;
    final official = c.publishedFields;
    final locked =
        readOnly ||
        proposals.values.any((p) => p.status.startsWith(tr.approved));
    final blocked = _busy || (correction && draft.trim().isEmpty);
    final sections = [..._subjects(report?['sectionResults'])];
    return SheetForm(
      action: readOnly
          ? Text(tr.reportCardStatusPublished)
          : widget.onNext != null && !correction
          ? ActionPair(
              secondary: OutlinedButton(
                key: const ValueKey('comment-save'),
                onPressed: blocked ? null : _save,
                child: Text(tr.save),
              ),
              primary: FilledButton(
                key: const ValueKey('comment-next'),
                onPressed: blocked ? null : () => _save(next: true),
                child: Text(
                  words(context, 'Enregistrer et suivant', 'Save and next'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : FilledButton(
              key: const ValueKey('comment-save'),
              onPressed: blocked ? null : _save,
              child: Text(correction ? tr.workflowRequestCorrection : tr.save),
            ),
      children: [
        Text(c.studentName.value, style: text.titleLarge),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (widget.period case final period?)
              MobileStatus(icon: Icons.date_range_outlined, label: period),
            if (report != null)
              report['status'] == 'published'
                  ? MobileStatus(
                      tone: MobileTone.success,
                      icon: Icons.verified_outlined,
                      label: tr.reportCardStatusPublished,
                    )
                  : MobileStatus(
                      icon: Icons.edit_note,
                      label: tr.reportCardStatusDraft,
                    ),
            if (report?['calculationStale'] == true)
              MobileStatus(
                tone: MobileTone.warning,
                icon: Icons.update,
                label: tr.reportCardNeedsUpdating,
              ),
          ],
        ),
        if (report?['overallAverage'] is num)
          MobileCard(
            child: GradeValue(
              averageText(
                context,
                (report!['overallAverage'] as num).toDouble(),
                report['grading'] as Map?,
              ),
              report,
              allowHistoricalOverallRank: true,
              style: text.headlineMedium,
            ),
          ),
        for (final field in c.fields.value) ...[
          if (correction)
            MobileNote(
              icon: Icons.verified_outlined,
              text: tr.publishedComment(official[field.sectionId] ?? ''),
            ),
          if (proposals[field.sectionId] case final proposal?)
            MobileNote(
              tone: MobileTone.warning,
              icon: Icons.hourglass_empty,
              text: '${proposal.status} · ${proposal.text}',
            ),
          TextField(
            key: ValueKey('comment-${field.sectionId}'),
            controller: _texts[field.sectionId],
            enabled: !locked,
            onChanged: (_) => c.persistDraft(_comments),
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: field.isHomeroom
                  ? tr.homeroomTeacherComment
                  : field.label,
              alignLabelWithHint: true,
            ),
          ),
        ],
        if (correction && !readOnly)
          TextField(
            key: const ValueKey('comment-reason'),
            controller: _reason,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: tr.marksCorrectionReason,
              alignLabelWithHint: true,
            ),
            onChanged: editor.replace,
          ),
        if (c.saveMessage.value.isNotEmpty)
          MobileNote(icon: Icons.info_outline, text: c.saveMessage.value),
        if (sections.isNotEmpty)
          MobileSection(
            title: words(context, 'Par matière', 'By subject'),
            child: MobileRows(
              children: [
                for (final section in sections)
                  MobileRow(
                    title:
                        section['name'] as String? ?? tr.teachingSelectSubject,
                    subtitle: section['comment'] as String? ?? tr.commentNeeded,
                    maxSubtitleLines: 6,
                    below: GradeLine(section),
                  ),
              ],
            ),
          ),
        if (report?['calculationStale'] == true)
          Text(
            tr.theseResultsReflectTheMostRecentCalculation,
            style: text.bodyMedium,
          ),
      ],
    );
  });
}

Iterable<Map> _subjects(dynamic rows) sync* {
  for (final row in (rows as List? ?? []).whereType<Map>()) {
    if (row['classSubjectId'] != null) yield row;
    yield* _subjects(row['subResults']);
  }
}
