import '../../app/workspace_navigation.dart';
import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/leave_guard.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/action_bar.dart';
import '../../live/entity_queries.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../inbox/live_inbox_controller.dart';
import 'incidents_page.dart';
import 'pupil_picker.dart';

/// Writing to a family, or reporting what happened in class.
class NewRecordForm extends StatefulWidget {
  const NewRecordForm({
    super.key,
    required this.message,
    this.classId,
    this.studentId,
  });
  final bool message;

  /// Known already when opened from a class or a pupil.
  final String? classId, studentId;
  @override
  State<NewRecordForm> createState() => _NewRecordFormState();
}

class _NewRecordFormDraft {
  _NewRecordFormDraft(this.date);
  final requestId = newSchoolRequestId();
  String? classId;
  String? studentId;
  String? guardianId;
  List<Map<String, dynamic>> pupils = [];
  List<Map<String, dynamic>> guardians = [];
  Set<String> participants = {};
  Set<String> savedParticipants = {};
  DateTime date;
  String kind = 'minor_infraction';
  String error = '';
  bool busy = false;
  bool dirty = false;
  bool recorded = false;
  bool committed = false;
  int lookup = 0;
}

class _NewRecordFormState
    extends ScopedEditorState<NewRecordForm, _NewRecordFormDraft> {
  @override
  _NewRecordFormDraft createDraft() =>
      _NewRecordFormDraft(SchoolClock.of(LScope.of(context)).read());

  final title = TextEditingController(), body = TextEditingController();

  late final SchoolClient client = context.levit.find<SchoolClientFactory>()();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !editor.isCurrent) return;
      final id =
          widget.classId ??
          context.levit
              .find<TeacherContextController>()
              .activeAssignment
              ?.classGroupId;
      if (id != null) unawaited(loadClass(id, pupil: widget.studentId));
    });
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> loadClass(String id, {String? pupil}) {
    editor.cancelTask('loadGuardians');
    return editor.runLatestOrNull<void>(
      'loadClass',
      (task) => _loadClass(task, id, pupil: pupil),
      metadata: personalTask,
    );
  }

  Future<void> _loadClass(
    LevitTaskContext task,
    String id, {
    String? pupil,
  }) async {
    final client = this.client.cancelledBy(task.cancelled);
    if (!mounted || !editor.isCurrent) return;
    final seq = ++draft.lookup;
    editor.edit((draft) {
      draft.classId = id;
      draft.studentId = draft.guardianId = null;
      draft.pupils = [];
      draft.guardians = [];
      draft.participants = {};
      draft.error = '';
    });
    try {
      final year = context.levit
          .find<AcademicYearController>()
          .selectedYearId
          .value;
      final rows = await client.enrollments.listAll(
        activeEnrollmentsForClass(id, academicYearId: year),
      );
      if ((!mounted || !editor.isCurrent) || seq != draft.lookup) return;
      final ids = rows.map((r) => r['studentId'] as String).toSet().toList();
      final students = ids.isEmpty
          ? <Map<String, dynamic>>[]
          : await client.students.listAll(entitiesByIds(ids));
      if ((mounted && editor.isCurrent) && seq == draft.lookup)
        editor.edit((draft) => draft.pupils = students);
      if (pupil == null || !students.any((s) => s['id'] == pupil)) return;
      if (widget.message) {
        // Already inside a task, which cannot start another one.
        await _loadGuardians(pupil, task);
      } else if (mounted && editor.isCurrent) {
        editor.edit((draft) => draft.participants = {pupil});
      }
    } catch (e) {
      task.throwIfCancelled();
      if ((mounted && editor.isCurrent) && seq == draft.lookup) {
        editor.edit(
          (draft) => draft.error = context.tr.couldNotLoadStudents(e),
        );
      }
    }
  }

  Future<void> loadGuardians(String id) => editor.runLatestOrNull<void>(
    'loadGuardians',
    (task) => _loadGuardians(id, task),
    metadata: personalTask,
  );
  Future<void> _loadGuardians(String id, LevitTaskContext task) async {
    final client = this.client.cancelledBy(task.cancelled);
    if (!mounted || !editor.isCurrent) return;
    final seq = ++draft.lookup;
    editor.edit((draft) {
      draft.studentId = id;
      draft.guardianId = null;
      draft.guardians = [];
      draft.error = '';
    });
    try {
      final response = await client.runQuery(
        'list-teacher-guardian-recipients',
        {'classGroupId': draft.classId, 'studentId': id},
      );
      if ((mounted && editor.isCurrent) && seq == draft.lookup) {
        editor.edit((draft) {
          draft.guardians = (response['guardians'] as List)
              .cast<Map<String, dynamic>>();
          // Nothing to choose when the pupil has one guardian.
          if (draft.guardians.length == 1) {
            draft.guardianId = draft.guardians.single['id'] as String;
          }
        });
      }
    } catch (e) {
      task.throwIfCancelled();
      if ((mounted && editor.isCurrent) && seq == draft.lookup) {
        editor.edit(
          (draft) => draft.error = context.tr.guardiansUnavailable(e),
        );
      }
    }
  }

  Future<void> submit() =>
      editor.runJoin<void>('submit', _submit, metadata: personalTask);
  Future<void> _submit(LevitTaskContext task) async {
    if (!mounted || !editor.isCurrent) return;
    if (draft.busy ||
        draft.committed ||
        draft.classId == null ||
        title.text.trim().isEmpty ||
        body.text.trim().isEmpty ||
        (widget.message && draft.guardianId == null)) {
      return;
    }
    editor.edit((draft) {
      draft.busy = true;
      draft.error = '';
    });
    try {
      if (widget.message) {
        final thread = await client.runCommand('start-teacher-conversation', {
          'classGroupId': draft.classId,
          'studentId': draft.studentId,
          'guardianId': draft.guardianId,
          'subject': title.text.trim(),
          'body': body.text.trim(),
          'requestId': draft.requestId,
        });
        if (!mounted || !editor.isCurrent) return;
        await context.levit.find<LiveInboxController>().loadInbox();
        if (mounted && editor.isCurrent)
          await openSaved('/inbox/conversation/${thread['id']}');
      } else {
        if (!draft.recorded) {
          try {
            await client.runCommand('record-incident', {
              'id': draft.requestId,
              'schoolId': context.levit
                  .find<AppSessionController>()
                  .grants
                  .value!
                  .schoolId,
              'classGroupId': draft.classId,
              'date': draft.date.toUtc().toIso8601String(),
              'kind': draft.kind,
              'title': title.text.trim(),
              'description': body.text.trim(),
            });
          } on Object {
            final existing = await client.incidents.get(draft.requestId);
            if (existing['classGroupId'] != draft.classId ||
                existing['title'] != title.text.trim()) {
              rethrow;
            }
          }
          draft.recorded = true;
        }
        for (final pupil in draft.participants.difference(
          draft.savedParticipants,
        )) {
          final linkId = '${draft.requestId}-$pupil';
          try {
            await client.runCommand('add-student-involvement', {
              'id': linkId,
              'incidentId': draft.requestId,
              'studentId': pupil,
              'role': 'subject',
            });
          } on Object {
            // A lost response can leave a committed association on the server.
            final saved = await client.studentIncidentInvolvements.list({
              'incidentId': draft.requestId,
            });
            if (!saved.any(
              (row) => row['id'] == linkId && row['studentId'] == pupil,
            )) {
              rethrow;
            }
          }
          draft.savedParticipants.add(pupil);
        }
        if (mounted && editor.isCurrent)
          await openSaved('/incidents/${draft.classId}/${draft.requestId}');
      }
    } catch (e) {
      if (!mounted || !editor.isCurrent) return;
      if (widget.message &&
          e is ApiError &&
          [403, 404].contains(e.status) &&
          draft.studentId != null) {
        // Already inside the submit task, which cannot start another one.
        await _loadGuardians(draft.studentId!, task);
      }
      if (mounted && editor.isCurrent) {
        editor.edit(
          (draft) => draft.error = draft.recorded
              ? context.tr.incidentSavedStillToLink(
                  draft.participants
                      .difference(draft.savedParticipants)
                      .map(
                        (id) => PupilPicker.nameOf(
                          draft.pupils.firstWhere((p) => p["id"] == id),
                        ),
                      )
                      .join(", "),
                  e,
                )
              : context.tr.couldNotSaveChangesLabel(e),
        );
      }
    } finally {
      if (mounted && editor.isCurrent)
        editor.edit((draft) => draft.busy = false);
    }
  }

  Future<void> openSaved(String path) async {
    // Publish the successful write to the sheet's exit guard before routing.
    editor.edit((draft) {
      draft.committed = true;
      draft.dirty = false;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && editor.isCurrent) context.go(path);
  }

  @override
  Widget buildEditor(BuildContext context) => LWatch(() => _buildForm(context));

  Widget _buildForm(BuildContext context) {
    final tr = context.tr;
    final classes = context.levit
        .find<TeacherContextController>()
        .assignedClasses
        .value;
    final fixed = draft.busy || draft.recorded;
    void changed(String _) => editor.edit((draft) => draft.dirty = true);
    final classChoice = classes.length < 2
        ? null
        : Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final c in classes)
                ChoiceChip(
                  label: Text(c.label),
                  selected: c.id == draft.classId,
                  onSelected: fixed
                      ? null
                      : (_) {
                          if (c.id != draft.classId) loadClass(c.id);
                        },
                ),
            ],
          );
    final subject = TextField(
      key: const ValueKey('record-title'),
      controller: title,
      enabled: !fixed,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: widget.message ? tr.messagingSubject : tr.titleLabel,
      ),
      onChanged: changed,
    );
    final text = TextField(
      key: const ValueKey('record-body'),
      controller: body,
      enabled: !fixed,
      minLines: 4,
      maxLines: 10,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: widget.message ? tr.firstMessage : tr.whatHappened,
        alignLabelWithHint: true,
      ),
      onChanged: changed,
    );
    return LeaveGuard(
      dirty: draft.dirty && !draft.committed,
      busy: draft.busy,
      child: SheetForm(
        action: FilledButton(
          onPressed:
              draft.busy ||
                  draft.committed ||
                  draft.classId == null ||
                  title.text.trim().isEmpty ||
                  body.text.trim().isEmpty ||
                  (widget.message && draft.guardianId == null)
              ? null
              : submit,
          child: Text(
            widget.message
                ? tr.messagingSend
                : draft.recorded
                ? tr.retryLinkingStudents
                : tr.saveIncident,
          ),
        ),
        children: [
          ?classChoice,
          if (draft.error.isNotEmpty)
            MobileNote(
              tone: MobileTone.error,
              icon: Icons.error_outline,
              text: draft.error,
            ),
          if (widget.message) ...[
            if (draft.pupils.isNotEmpty)
              PupilPicker(
                key: ValueKey(('pupil', draft.classId)),
                single: true,
                pupils: draft.pupils,
                selected: {?draft.studentId},
                onChanged: draft.busy
                    ? null
                    : (id) {
                        draft.dirty = true;
                        loadGuardians(id);
                      },
              ),
            if (draft.guardians.isNotEmpty) ...[
              MobileSectionTitle(title: tr.guardianRecipient),
              MobileRows(
                children: [
                  for (final g in draft.guardians)
                    MobileRow(
                      key: ValueKey('guardian-${g['id']}'),
                      title: g['name'] as String,
                      selected: g['id'] == draft.guardianId,
                      chevron: false,
                      leading: Icon(
                        g['id'] == draft.guardianId
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: g['id'] == draft.guardianId
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      onTap: draft.busy
                          ? null
                          : () => editor.edit(
                              (draft) => draft.guardianId = g['id'] as String,
                            ),
                    ),
                ],
              ),
            ],
            if (draft.studentId != null) ...[subject, text],
          ] else ...[
            IncidentKindChoices(
              selected: draft.kind,
              onSelected: fixed
                  ? null
                  : (kind) => editor.edit((draft) {
                      draft.dirty = true;
                      draft.kind = kind;
                    }),
            ),
            subject,
            text,
            MobileRows(
              children: [
                MobileRow(
                  icon: Icons.event_outlined,
                  title: toBeginningOfSentence(dayText(context, draft.date)),
                  onTap: fixed ? null : _pickDate,
                ),
              ],
            ),
            if (draft.pupils.isNotEmpty) ...[
              MobileSectionTitle(
                title: words(context, 'Élèves concernés', 'Students involved'),
              ),
              PupilPicker(
                key: ValueKey(('pupils', draft.classId)),
                pupils: draft.pupils,
                selected: draft.participants,
                onChanged: fixed
                    ? null
                    : (id) => editor.edit((draft) {
                        draft.dirty = true;
                        if (!draft.participants.remove(id)) {
                          draft.participants.add(id);
                        }
                      }),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final selected = await showWorkspaceDatePicker(
      context: context,
      initialDate: draft.date,
      firstDate: DateTime(2000),
      lastDate: SchoolClock.of(LScope.of(context)).read(),
    );
    if (selected != null && mounted && editor.isCurrent) {
      editor.edit((draft) {
        draft.dirty = true;
        draft.date = selected;
      });
    }
  }
}
