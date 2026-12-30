import '../../design/workspace_layout.dart';
import '../../app/workspace_navigation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../live/entity_queries.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../inbox/live_inbox_controller.dart';

class NewRecordForm extends StatefulWidget {
  const NewRecordForm({super.key, required this.message});
  final bool message;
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
  bool confirming = false;
  bool recorded = false;
  String pupilSearch = '';
  bool committed = false;
  int lookup = 0;
  int classPickerRevision = 0;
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
      final active = context.levit
          .find<TeacherContextController>()
          .activeAssignment;
      if (active != null) loadClass(active.classGroupId);
    });
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> loadClass(String id) =>
      editor.runLatestOrNull<void>('loadClass', (_) => _loadClass(id));
  Future<void> _loadClass(String id) async {
    if (!mounted || !editor.isCurrent) return;
    final seq = ++draft.lookup;
    editor.edit((draft) {
      draft.classId = id;
      draft.studentId = draft.guardianId = null;
      draft.pupilSearch = '';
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
    } catch (e) {
      if ((mounted && editor.isCurrent) && seq == draft.lookup) {
        editor.edit(
          (draft) => draft.error = context.tr.couldNotLoadStudents(e),
        );
      }
    }
  }

  Future<void> loadGuardians(String id) =>
      editor.runLatestOrNull<void>('loadGuardians', (_) => _loadGuardians(id));
  Future<void> _loadGuardians(String id) async {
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
        editor.edit(
          (draft) => draft.guardians = (response['guardians'] as List)
              .cast<Map<String, dynamic>>(),
        );
      }
    } catch (e) {
      if ((mounted && editor.isCurrent) && seq == draft.lookup) {
        editor.edit(
          (draft) => draft.error = context.tr.guardiansUnavailable(e),
        );
      }
    }
  }

  Future<void> submit() => editor.runJoin<void>('submit', (_) => _submit());
  Future<void> _submit() async {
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
        await _loadGuardians(draft.studentId!);
      }
      if (mounted && editor.isCurrent) {
        editor.edit(
          (draft) => draft.error = draft.recorded
              ? context.tr.incidentSavedStillToLink(
                  draft.participants
                      .difference(draft.savedParticipants)
                      .map(
                        (id) => label(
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

  String label(Map row) => '${row['firstName']} ${row['lastName']}';
  @override
  Widget buildEditor(BuildContext context) => LWatch(() => _buildForm(context));

  Widget _buildForm(BuildContext context) {
    final tc = context.levit.find<TeacherContextController>();
    final visiblePupils = draft.pupils.where(
      (p) =>
          p['id'] == draft.studentId ||
          draft.participants.contains(p['id']) ||
          _searchName(label(p)).contains(draft.pupilSearch),
    );
    return PopScope(
      canPop: draft.committed || (!draft.dirty && !draft.busy),
      onPopInvokedWithResult: (popped, _) async {
        if (popped || draft.busy || draft.confirming) return;
        draft.confirming = true;
        final discard = await confirmWorkspaceDiscard(context);
        if (!mounted || !editor.isCurrent) return;
        draft.confirming = false;
        if (!discard) return;
        editor.edit((draft) => draft.dirty = false);
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          closeWorkspaceSheet(context);
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          WorkspaceColumns(
            sectionSpacing: 12,
            first: [
              DropdownButtonFormField<String>(
                key: ValueKey((draft.classId, draft.classPickerRevision)),
                isExpanded: true,
                initialValue: draft.classId,
                decoration: InputDecoration(
                  labelText: context.tr.teachingSelectClass,
                ),
                items: [
                  for (final c in tc.assignedClasses.value.where(
                    (c) => tc.visibleClassGroupIds.contains(c.id),
                  ))
                    DropdownMenuItem(value: c.id, child: Text(c.label)),
                ],
                onChanged: draft.busy || draft.recorded
                    ? null
                    : (id) async {
                        if (id == null || id == draft.classId) return;
                        if (draft.dirty &&
                            !await confirmWorkspaceDiscard(context)) {
                          if (mounted && editor.isCurrent)
                            editor.edit((draft) => draft.classPickerRevision++);
                          return;
                        }
                        if (!mounted || !editor.isCurrent) return;
                        title.clear();
                        body.clear();
                        editor.edit((draft) => draft.dirty = false);
                        await loadClass(id);
                      },
              ),
              if (draft.pupils.isNotEmpty)
                TextField(
                  key: ValueKey(('search', draft.classId)),
                  decoration: InputDecoration(
                    labelText: context.tr.searchForAStudent,
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (text) => editor.edit(
                    (draft) => draft.pupilSearch = _searchName(text.trim()),
                  ),
                ),
              if (draft.pupilSearch.isNotEmpty && visiblePupils.isEmpty)
                Text(context.tr.noStudentsFound),
              if (widget.message) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey(draft.classId),
                  initialValue: draft.studentId,
                  decoration: InputDecoration(labelText: context.tr.student),
                  items: [
                    for (final p in visiblePupils)
                      DropdownMenuItem(
                        value: p['id'] as String,
                        child: Text(label(p)),
                      ),
                  ],
                  onChanged: draft.busy
                      ? null
                      : (id) {
                          if (id != null) {
                            draft.dirty = true;
                            loadGuardians(id);
                          }
                        },
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey((draft.studentId, draft.guardianId)),
                  initialValue: draft.guardianId,
                  decoration: InputDecoration(
                    labelText: context.tr.guardianRecipient,
                  ),
                  items: [
                    for (final g in draft.guardians)
                      DropdownMenuItem(
                        value: g['id'] as String,
                        child: Text(g['name'] as String),
                      ),
                  ],
                  onChanged: draft.busy
                      ? null
                      : (id) => editor.edit((draft) => draft.guardianId = id),
                ),
              ] else ...[
                ListTile(
                  title: Text(
                    'Date · ${MaterialLocalizations.of(context).formatMediumDate(draft.date)}',
                  ),
                  onTap: draft.busy || draft.recorded
                      ? null
                      : () async {
                          final selected = await showWorkspaceDatePicker(
                            context: context,
                            initialDate: draft.date,
                            firstDate: DateTime(2000),
                            lastDate: SchoolClock.of(LScope.of(context)).read(),
                          );
                          if (selected != null &&
                              (mounted && editor.isCurrent)) {
                            editor.edit((draft) {
                              draft.dirty = true;
                              draft.date = selected;
                            });
                          }
                        },
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: draft.kind,
                  decoration: InputDecoration(
                    labelText: context.tr.incidentType,
                  ),
                  items: [
                    for (final e in {
                      'minor_infraction': context.tr.workflowIncidentMinor,
                      'major_infraction': context.tr.workflowIncidentMajor,
                      'positive': context.tr.positiveIncident,
                      'emergency': context.tr.workflowIncidentEmergency,
                    }.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: draft.busy || draft.recorded
                      ? null
                      : (v) => editor.edit((draft) {
                          draft.dirty = true;
                          draft.kind = v!;
                        }),
                ),
                for (final p in visiblePupils)
                  CheckboxListTile(
                    title: Text(label(p)),
                    value: draft.participants.contains(p['id']),
                    onChanged: draft.busy || draft.recorded
                        ? null
                        : (v) => editor.edit((draft) {
                            draft.dirty = true;
                            if (v == true) {
                              draft.participants.add(p['id'] as String);
                            } else {
                              draft.participants.remove(p['id']);
                            }
                          }),
                  ),
              ],
              if (draft.recorded && draft.error.isNotEmpty) Text(draft.error),
            ],
            second: [
              TextField(
                controller: title,
                enabled: !draft.busy && !draft.recorded,
                decoration: InputDecoration(
                  labelText: widget.message
                      ? context.tr.messagingSubject
                      : context.tr.titleLabel,
                ),
                onChanged: (_) => editor.edit((draft) => draft.dirty = true),
              ),
              TextField(
                controller: body,
                enabled: !draft.busy && !draft.recorded,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: widget.message
                      ? context.tr.firstMessage
                      : context.tr.whatHappened,
                ),
                onChanged: (_) => editor.edit((draft) => draft.dirty = true),
              ),
              if (!draft.recorded && draft.error.isNotEmpty) Text(draft.error),
              FilledButton(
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
                      ? context.tr.messagingSend
                      : draft.recorded
                      ? context.tr.retryLinkingStudents
                      : context.tr.saveIncident,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _searchName(String name) {
  const accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'ï': 'i',
    'î': 'i',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'œ': 'oe',
  };
  return name.toLowerCase().replaceAllMapped(
    RegExp('[àâäéèêëïîôöùûüçœ]'),
    (match) => accents[match[0]]!,
  );
}
