import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/components.dart';
import '../../design/components/action_bar.dart';
import 'live_session_controller.dart';

typedef SaveRollEntry =
    Future<bool> Function(
      LiveSessionStudent row,
      AttendanceStatus status,
      String? comment,
      String? correctionReason,
    );

class RollCall extends StatefulWidget {
  const RollCall({
    super.key,
    required this.rows,
    required this.submitted,
    required this.busy,
    this.savingDraft = false,
    required this.pending,
    this.conflict = false,
    required this.message,
    required this.onSave,
    required this.onFinish,
    required this.onBulk,
    required this.onSync,
    required this.onMove,
    required this.windowOpen,
    required this.schoolTime,
    this.afterFinish,
  });
  final List<LiveSessionStudent> rows;
  final bool submitted, busy, savingDraft, pending, conflict, windowOpen;
  final String message;
  final DateTime Function(DateTime) schoolTime;
  final SaveRollEntry onSave;
  final Future<void> Function() onFinish, onBulk, onSync;
  final Future<bool> Function(LiveSessionStudent row, bool departure) onMove;

  /// What to do next, said once the roll is finished.
  final Widget? afterFinish;
  @override
  State<RollCall> createState() => _RollCallState();
}

class _RollCallDraft {
  String? pupil;
  bool writing = false;
  bool photoWriting = false;
  final choices = <String, ({AttendanceStatus status, Object token})>{};
}

class _RollCallState extends ScopedEditorState<RollCall, _RollCallDraft> {
  @override
  _RollCallDraft createDraft() => _RollCallDraft();

  Timer? photoTapGuard;
  final scroll = ScrollController();
  // Show the latest tap immediately, including while an earlier revision saves.

  final _rowWrites = <Future<bool>>{};
  final _cards = <String, ({Record inputs, Widget card})>{};

  AttendanceStatus? visibleStatus(LiveSessionStudent row) =>
      draft.choices[row.studentId]?.status ?? row.status;

  Future<void> markInRoster(
    LiveSessionStudent row,
    AttendanceStatus status,
  ) async {
    if (draft.writing ||
        widget.busy ||
        widget.submitted ||
        visibleStatus(row) == status) {
      return;
    }
    final token = Object();
    editor.edit(
      (draft) => draft.choices[row.studentId] = (status: status, token: token),
    );
    final write = Future.sync(
      () => widget.onSave(row, status, row.reason, null),
    );
    _rowWrites.add(write);
    try {
      await write;
    } finally {
      _rowWrites.remove(write);
      if ((mounted && editor.isCurrent) &&
          draft.choices[row.studentId]?.token == token) {
        editor.edit((draft) => draft.choices.remove(row.studentId));
      }
    }
  }

  Future<void> afterRowWrites(Future<void> Function() action) async {
    await Future.wait(_rowWrites.toList());
    if (mounted && editor.isCurrent) await action();
  }

  @override
  void didUpdateWidget(covariant RollCall oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.rows, oldWidget.rows)) {
      final ids = widget.rows.map((row) => row.studentId).toSet();
      _cards.removeWhere((id, _) => !ids.contains(id));
    }
    // What comes next is written at the top of a finished roll.
    if (widget.submitted && !oldWidget.submitted && scroll.hasClients) {
      scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    photoTapGuard?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> perform(Future<void> Function() action) async {
    if (draft.writing || widget.busy) return;
    editor.edit((draft) => draft.writing = true);
    try {
      await action();
    } finally {
      if (mounted && editor.isCurrent)
        editor.edit((draft) => draft.writing = false);
    }
  }

  Future<void> markInPhoto(
    LiveSessionStudent row,
    AttendanceStatus status,
  ) async {
    if (draft.photoWriting ||
        draft.writing ||
        widget.busy ||
        widget.savingDraft ||
        photoTapGuard?.isActive == true) {
      return;
    }
    draft.photoWriting = true;
    try {
      final saved = await widget.onSave(row, status, row.reason, null);
      if (!saved ||
          (!mounted || !editor.isCurrent) ||
          draft.pupil != row.studentId)
        return;
      final index = widget.rows.indexWhere((r) => r.studentId == row.studentId);
      photoTapGuard = Timer(const Duration(milliseconds: 300), () {});
      editor.edit(
        (draft) => draft.pupil = index >= 0 && index + 1 < widget.rows.length
            ? widget.rows[index + 1].studentId
            : null,
      );
    } finally {
      draft.photoWriting = false;
    }
  }

  Future<void> details(LiveSessionStudent row) async {
    await showWorkspaceEditor<void>(
      context: context,
      title: row.fullName,
      fitContent: true,
      builder: (ctx, close) => _PupilDetails(
        row: row,
        submitted: widget.submitted,
        windowOpen: widget.windowOpen,
        schoolTime: widget.schoolTime,
        onSave: widget.onSave,
        onMove: widget.onMove,
        close: () => close(null),
      ),
    );
  }

  @override
  Widget buildEditor(BuildContext context) {
    final rows = widget.rows;
    if (rows.isEmpty && widget.busy) {
      return const Center(child: CircularProgressIndicator());
    }
    final count = rows.where((r) => visibleStatus(r) != null).length;
    final index = rows.indexWhere((r) => r.studentId == draft.pupil);
    final photo = !widget.submitted && index >= 0;
    final enabled = !widget.busy && !draft.writing;
    return Column(
      children: [
        Expanded(
          child: photo
              ? _onePupil(context, index, enabled)
              : _roster(context, enabled),
        ),
        if (!widget.submitted && rows.isNotEmpty)
          ActionBar(
            child: photo
                ? _PhotoStatusButtons(
                    current: visibleStatus(rows[index]),
                    onSelect: enabled
                        ? (s) => markInPhoto(rows[index], s)
                        : null,
                  )
                : _finish(context, count, enabled),
          ),
      ],
    );
  }

  Widget? _notice(BuildContext context) => widget.conflict
      ? MobileNote(
          tone: MobileTone.error,
          icon: Icons.sync_problem,
          text: context.tr.rollConflictProfile,
          action: context.tr.myProfile,
          onAction: () => context.push('/account'),
        )
      : widget.rows.isEmpty && widget.message.isNotEmpty
      ? MobileNote(
          icon: Icons.cloud_off_outlined,
          text: widget.message,
          action: context.tr.retry,
          onAction: widget.onSync,
        )
      : widget.pending
      ? MobileNote(
          tone: MobileTone.warning,
          icon: Icons.cloud_upload_outlined,
          text: context.tr.rollToSend,
          action: words(context, 'Envoyer', 'Send'),
          onAction: widget.busy ? null : widget.onSync,
        )
      : widget.message.isNotEmpty
      ? MobileNote(icon: Icons.info_outline, text: widget.message)
      : null;

  Widget _summary(BuildContext context, bool enabled) {
    final rows = widget.rows;
    int of(AttendanceStatus status) =>
        rows.where((r) => visibleStatus(r) == status).length;
    final absent = of(AttendanceStatus.absent),
        late = of(AttendanceStatus.late);
    final count = Text(
      [
        words(context, '${rows.length} élèves', '${rows.length} students'),
        if (absent > 0)
          words(
            context,
            absent == 1 ? '1 absent' : '$absent absents',
            '$absent absent',
          ),
        if (late > 0) words(context, '$late en retard', '$late late'),
      ].join(' · '),
      style: Theme.of(context).textTheme.titleMedium,
    );
    if (widget.submitted) return count;
    final oneByOne = TextButton.icon(
      key: const ValueKey('roll-one-by-one'),
      onPressed: enabled
          ? () => editor.edit(
              (draft) => draft.pupil =
                  (rows.where((r) => visibleStatus(r) == null).firstOrNull ??
                          rows.first)
                      .studentId,
            )
          : null,
      icon: const Icon(Icons.portrait_outlined),
      label: Text(context.tr.rollOneByOne),
    );
    return mobileLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [count, oneByOne],
          )
        : Row(
            children: [
              Expanded(child: count),
              oneByOne,
            ],
          );
  }

  Widget _roster(BuildContext context, bool enabled) {
    final rows = widget.rows;
    final notice = _notice(context);
    return MobileWidth(
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (widget.submitted && widget.afterFinish != null) ...[
            widget.afterFinish!,
            const SizedBox(height: 12),
          ],
          if (notice != null) ...[notice, const SizedBox(height: 12)],
          if (rows.isEmpty)
            MobileNote(
              icon: Icons.groups_outlined,
              text: context.tr.noStudentsToRecord,
            )
          else ...[
            _summary(context, enabled),
            const SizedBox(height: 8),
            MobileRows(
              children: [for (final row in rows) rosterRow(row, enabled)],
            ),
          ],
        ],
      ),
    );
  }

  /// What is left, then the two taps that end a roll call: everyone else is
  /// here, and finished.
  Widget _finish(BuildContext context, int count, bool enabled) {
    final total = widget.rows.length, left = total - count;
    final text = Theme.of(context).textTheme;
    final ready =
        enabled &&
        left == 0 &&
        !widget.conflict &&
        !widget.pending &&
        !widget.savingDraft &&
        _rowWrites.isEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(child: MobileBar(value: count / total)),
            Text(
              context.tr.rollRosterCount(total, count),
              style: text.labelLarge,
            ),
          ],
        ),
        if (left > 0)
          FilledButton.icon(
            key: const ValueKey('roll-mark-remaining'),
            onPressed: enabled
                ? () => perform(() => afterRowWrites(widget.onBulk))
                : null,
            icon: const Icon(Icons.done_all),
            label: Text(
              count == 0
                  ? words(context, 'Tous présents', 'Everyone is here')
                  : left == 1
                  ? words(
                      context,
                      'Le dernier est présent',
                      'The last one is here',
                    )
                  : words(
                      context,
                      'Les $left autres sont présents',
                      'The other $left are here',
                    ),
            ),
          )
        else
          FilledButton.icon(
            key: const ValueKey('roll-finish'),
            onPressed: ready ? () => perform(widget.onFinish) : null,
            icon: const Icon(Icons.check),
            label: Text(context.tr.attendanceFinish),
          ),
      ],
    );
  }

  Widget _onePupil(BuildContext context, int index, bool enabled) {
    final rows = widget.rows, row = rows[index];
    final notice = _notice(context);
    void go(int to) => editor.edit((draft) => draft.pupil = rows[to].studentId);
    return MobileWidth(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr.rollPosition(index + 1, rows.length),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: enabled
                    ? () => editor.edit((draft) => draft.pupil = null)
                    : null,
                icon: const Icon(Icons.list),
                label: Text(context.tr.rollList),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).previousPageTooltip,
                onPressed: enabled && index > 0 ? () => go(index - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: ExcludeSemantics(
                  child: Center(
                    child: PersonAvatar(
                      key: ValueKey(row.studentId),
                      initials: row.initials,
                      photoUrl: row.photoUrl,
                      radius: 76,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                onPressed: enabled && index + 1 < rows.length
                    ? () => go(index + 1)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            row.fullName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (notice != null) ...[const SizedBox(height: 16), notice],
        ],
      ),
    );
  }

  Widget rosterRow(LiveSessionStudent row, bool enabled) {
    final status = visibleStatus(row);
    final departure = row.departedAt == null
        ? null
        : widget.schoolTime(row.departedAt!);
    // Daily attendance can supply fresh row objects on every notification.
    // Reuse unchanged rows by their visible inputs, not by object identity.
    final inputs = (
      row.fullName,
      row.initials,
      row.photoUrl,
      status,
      row.reason,
      departure,
      row.pendingCorrection != null,
      widget.submitted,
      enabled,
    );
    final cached = _cards[row.studentId];
    if (cached != null && cached.inputs == inputs) return cached.card;
    final id = row.studentId;
    LiveSessionStudent currentRow() =>
        widget.rows.firstWhere((r) => r.studentId == id);
    final card = Builder(
      key: ValueKey(id),
      builder: (context) {
        final large = mobileLargeText(context);
        final detail = [
          ?departure == null ? null : _departureLabel(context, departure),
          if (row.pendingCorrection != null)
            context.tr.workflowCorrectionPending,
          if (row.reason?.isNotEmpty ?? false) row.reason!,
        ].join(' · ');
        final Widget control = widget.submitted
            ? _StatusLabel(status: status, text: _statusText(context, status))
            : _Marks(
                pupil: row.fullName,
                current: status,
                onSelect: enabled ? (s) => markInRoster(currentRow(), s) : null,
              );
        final theme = Theme.of(context);
        final name = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.fullName, style: theme.textTheme.titleMedium),
            if (detail.isNotEmpty)
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: MobileText.detail,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          child: Flex(
            direction: large ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: large
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: large ? 0 : 1,
                child: Tooltip(
                  message: row.fullName,
                  excludeFromSemantics: true,
                  child: Semantics(
                    button: true,
                    hint: words(context, 'Détails', 'Details'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(MobileCorner.control),
                      onTap: enabled
                          ? () => afterRowWrites(() => details(currentRow()))
                          : null,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          spacing: 12,
                          children: [
                            ExcludeSemantics(
                              child: PersonAvatar(
                                initials: row.initials,
                                photoUrl: row.photoUrl,
                              ),
                            ),
                            Expanded(child: name),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8, height: 4),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                widthFactor: 1,
                child: control,
              ),
            ],
          ),
        );
      },
    );
    _cards[id] = (inputs: inputs, card: card);
    return card;
  }
}

/// Here or not here: the two marks of a roll call, one tap each.
class _Marks extends StatelessWidget {
  const _Marks({
    required this.pupil,
    required this.current,
    required this.onSelect,
  });

  final String pupil;
  final AttendanceStatus? current;
  final ValueChanged<AttendanceStatus>? onSelect;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final status in [AttendanceStatus.present, AttendanceStatus.absent])
        _mark(context, status),
    ],
  );

  Widget _mark(BuildContext context, AttendanceStatus status) {
    final scheme = Theme.of(context).colorScheme;
    final (soft, strong) = _colors(context, status);
    final selected = status == current;
    final label = _statusText(context, status);
    return Semantics(
      container: true,
      selected: selected,
      child: IconButton(
        key: ValueKey('mark-${status.name}-$pupil'),
        tooltip: '$label, $pupil',
        isSelected: selected,
        onPressed: onSelect == null
            ? null
            : () {
                if (!selected) onSelect!(status);
              },
        style: IconButton.styleFrom(
          fixedSize: const Size.square(44),
          backgroundColor: selected ? soft : null,
          foregroundColor: selected ? strong : scheme.onSurfaceVariant,
          disabledForegroundColor: selected ? strong : null,
          disabledBackgroundColor: selected ? soft : null,
          side: BorderSide(color: selected ? strong : scheme.outlineVariant),
        ),
        icon: Icon(
          status == AttendanceStatus.present ? Icons.check : Icons.close,
          size: 22,
        ),
      ),
    );
  }
}

String _statusText(BuildContext context, AttendanceStatus? s) => switch (s) {
  AttendanceStatus.present => context.tr.attendancePresent,
  AttendanceStatus.absent => context.tr.attendanceAbsent,
  AttendanceStatus.late => context.tr.attendanceLate,
  AttendanceStatus.excused => context.tr.rollExcused,
  null => context.tr.rollUnmarked,
};

String _departureLabel(BuildContext context, DateTime time) =>
    context.tr.rollLeftAt(clockText(context, time));

(Color, Color) _colors(BuildContext context, AttendanceStatus? status) {
  final colors = MobileColors.of(context);
  return switch (status) {
    AttendanceStatus.present => (colors.okSoft, colors.ok),
    AttendanceStatus.absent => (colors.dangerSoft, colors.danger),
    AttendanceStatus.late => (colors.warnSoft, colors.warn),
    _ => (colors.neutralSoft, colors.neutral),
  };
}

class _PhotoStatusButtons extends StatelessWidget {
  const _PhotoStatusButtons({required this.current, required this.onSelect});
  final AttendanceStatus? current;
  final ValueChanged<AttendanceStatus>? onSelect;
  @override
  Widget build(BuildContext context) {
    const choices = [AttendanceStatus.present, AttendanceStatus.absent];
    String label(AttendanceStatus s) => s == AttendanceStatus.present
        ? context.tr.attendancePresent
        : context.tr.attendanceAbsent;
    return Row(
      spacing: 12,
      children: [
        for (final s in choices)
          Expanded(
            child: Semantics(
              selected: current == s,
              child: FilledButton.icon(
                onPressed: onSelect == null ? null : () => onSelect!(s),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                  backgroundColor: _colors(context, s).$1,
                  foregroundColor: _colors(context, s).$2,
                ),
                icon: Icon(
                  current == s
                      ? Icons.check_circle
                      : s == AttendanceStatus.present
                      ? Icons.check
                      : Icons.close,
                ),
                label: Text(label(s)),
              ),
            ),
          ),
      ],
    );
  }
}

class AttendanceStatusPicker extends StatelessWidget {
  const AttendanceStatusPicker({
    super.key,
    required this.current,
    required this.onSelect,
    this.includeLate = false,
  });
  final AttendanceStatus? current;
  final ValueChanged<AttendanceStatus>? onSelect;
  final bool includeLate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final status in [
          AttendanceStatus.present,
          AttendanceStatus.absent,
          if (includeLate) AttendanceStatus.late,
        ])
          Builder(
            builder: (_) {
              final (background, foreground) = _colors(context, status);
              final selected = status == current;
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: ChoiceChip(
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                  tooltip: _statusText(context, status),
                  avatar: Icon(
                    status == AttendanceStatus.present
                        ? Icons.check
                        : status == AttendanceStatus.absent
                        ? Icons.close
                        : Icons.schedule,
                    size: 20,
                    color: selected ? foreground : scheme.onSurface,
                  ),
                  label: Text(_statusText(context, status)),
                  selected: selected,
                  showCheckmark: false,
                  checkmarkColor: foreground,
                  selectedColor: background,
                  labelStyle: TextStyle(
                    color: selected ? foreground : scheme.onSurface,
                  ),
                  side: BorderSide(
                    color: selected ? background : scheme.outlineVariant,
                  ),
                  onSelected: onSelect == null
                      ? null
                      : (_) {
                          if (!selected) onSelect!(status);
                        },
                ),
              );
            },
          ),
      ],
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status, required this.text});
  final AttendanceStatus? status;
  final String text;
  @override
  Widget build(BuildContext context) => MobileStatus(
    label: text,
    tone: switch (status) {
      AttendanceStatus.present => MobileTone.success,
      AttendanceStatus.absent => MobileTone.error,
      AttendanceStatus.late => MobileTone.warning,
      AttendanceStatus.excused => MobileTone.info,
      null => MobileTone.neutral,
    },
  );
}

class _PupilDetails extends StatefulWidget {
  const _PupilDetails({
    required this.row,
    required this.submitted,
    required this.windowOpen,
    required this.schoolTime,
    required this.onSave,
    required this.onMove,
    required this.close,
  });
  final LiveSessionStudent row;
  final bool submitted, windowOpen;
  final DateTime Function(DateTime) schoolTime;
  final SaveRollEntry onSave;
  final Future<bool> Function(LiveSessionStudent, bool) onMove;
  final VoidCallback close;
  @override
  State<_PupilDetails> createState() => _PupilDetailsState();
}

class _PupilDetailsDraft {
  _PupilDetailsDraft(this.selected, this.comment, this.reason);
  AttendanceStatus? selected;
  String comment;
  String reason;
  bool saving = false;
  bool rejected = false;
}

class _PupilDetailsState
    extends ScopedEditorState<_PupilDetails, _PupilDetailsDraft> {
  @override
  _PupilDetailsDraft createDraft() => _PupilDetailsDraft(
    AttendanceStatus.values
            .where((s) => s.name == proposal?['status'])
            .firstOrNull ??
        widget.row.status,
    proposal?['teacherExplanation'] as String? ?? widget.row.reason ?? '',
    widget.row.pendingCorrection?['reason'] as String? ?? '',
  );

  Map? get proposal => widget.row.pendingCorrection?['proposal'] as Map?;

  @override
  Widget buildEditor(BuildContext context) {
    final row = widget.row;
    Future<void> save(Future<bool> Function() action) async {
      if (draft.saving) return;
      editor.edit((draft) => draft.saving = true);
      try {
        final accepted = await action();
        if (!mounted || !editor.isCurrent) return;
        if (accepted) {
          widget.close();
        } else {
          editor.edit((draft) => draft.rejected = true);
        }
      } finally {
        if (mounted && editor.isCurrent)
          editor.edit((draft) => draft.saving = false);
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (row.departedAt != null)
            Text(_departureLabel(context, widget.schoolTime(row.departedAt!))),
          if (draft.rejected) Text(context.tr.rollWriteRejected),
          if (row.justification == 'excused') Text(context.tr.rollExcused),
          if (row.pendingCorrection != null)
            Text(context.tr.workflowCorrectionPending),
          if (widget.submitted &&
              widget.windowOpen &&
              row.departedAt == null &&
              row.status != null)
            OutlinedButton(
              onPressed: draft.saving
                  ? null
                  : () => save(() async {
                      return widget.onMove(
                        row,
                        row.status != AttendanceStatus.absent,
                      );
                    }),
              child: Text(
                row.status == AttendanceStatus.absent
                    ? context.tr.attendanceArrival
                    : context.tr.rollDeparture,
              ),
            ),
          AttendanceStatusPicker(
            current: draft.selected,
            includeLate: widget.submitted,
            onSelect: draft.saving
                ? null
                : (status) => editor.edit((draft) => draft.selected = status),
          ),
          TextFormField(
            initialValue: draft.comment,
            decoration: InputDecoration(
              labelText: context.tr.workflowTeacherExplanation,
            ),
            onChanged: (v) => editor.edit((draft) => draft.comment = v),
          ),
          if (widget.submitted)
            TextFormField(
              initialValue: draft.reason,
              decoration: InputDecoration(
                labelText: context.tr.marksCorrectionReason,
              ),
              onChanged: (v) => editor.edit((draft) => draft.reason = v),
            ),
          FilledButton(
            onPressed:
                draft.saving ||
                    draft.selected == null ||
                    (widget.submitted && draft.reason.trim().isEmpty)
                ? null
                : () => save(
                    () => widget.onSave(
                      row,
                      draft.selected!,
                      draft.comment.trim(),
                      widget.submitted ? draft.reason.trim() : null,
                    ),
                  ),
            child: Text(
              widget.submitted
                  ? context.tr.workflowRequestCorrection
                  : context.tr.save,
            ),
          ),
        ],
      ),
    );
  }
}
