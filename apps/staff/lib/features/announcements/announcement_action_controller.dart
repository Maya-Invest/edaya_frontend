import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'announcement_records.dart';
import 'announcements_controller.dart';

enum AnnouncementIssue { access, conflict, save, options }

class AnnouncementActionController extends LevitController
    with LevitTasksMixin {
  AnnouncementActionController(this.page, this.request, this.confirm);
  final AnnouncementsController page;
  final ActionRequest request;
  final Future<bool> Function(BuildContext) confirm;
  AnnouncementAction get action => request.action;
  bool get composing =>
      action == AnnouncementAction.create || action == AnnouncementAction.edit;
  bool get adding => action == AnnouncementAction.target;
  bool get active =>
      !isClosed &&
      scope?.isClosing != true &&
      page.active &&
      page.request == request;
  final _saving = LxVar(false), _loading = LxVar(false);
  final _issue = LxVar<AnnouncementIssue?>(null);
  bool get saving => _saving.value;
  bool get loading => _loading.value;
  AnnouncementIssue? get issue => _issue.value;
  final _version = LxVar(0);
  late final title = own(TextEditingController(text: request.item?['title']));
  late final content = own(
    TextEditingController(text: request.item?['content']),
  );
  late final _priority = own(
    LxVar<String>(request.item?['priority'] ?? 'normal'),
  );
  String get priority => _priority.value;
  final _kind = LxVar('school');
  String get kind => _kind.value;
  final _choices = LxVar<List<Json>>([], isSensitive: true);
  late final search = own(TextEditingController());
  final _needle = LxVar('', isSensitive: true);
  final _choice = LxVar<Json?>(null, isSensitive: true);
  Json? get choice => _choice.value;
  bool get needsChoice => adding && !broadcasts.contains(kind);
  Iterable<Json> get options => _choices.value
      .where(
        (row) => row['label'].toString().toLowerCase().contains(_needle.value),
      )
      .take(30);
  bool get duplicate =>
      adding &&
      audience(request.item!).any(
        (row) => row['targetKind'] == kind && row['targetId'] == choice?['id'],
      );
  late final String id = action == AnnouncementAction.create
      ? 'ann-${newUuid()}'
      : request.item!['id'];
  final _targetId = 'tgt-${newUuid()}';
  bool _saved = false;
  bool get dirty {
    _version.value;
    return composing &&
        (title.text != (request.item?['title'] ?? '') ||
            content.text != (request.item?['content'] ?? '') ||
            priority != (request.item?['priority'] ?? 'normal'));
  }

  bool get valid {
    _version.value;
    if (saving || loading || !active) return false;
    if (composing) {
      return title.text.trim().isNotEmpty &&
          content.text.trim().isNotEmpty &&
          dirty;
    }
    if (adding) return (!needsChoice || choice != null) && !duplicate;
    if (action == AnnouncementAction.publish) return page.canPublish;
    if (action == AnnouncementAction.delete) {
      return audience(request.item!).isEmpty;
    }
    return true;
  }

  @override
  void onInit() {
    super.onInit();
    own(page.shell.router.guardExit(_guard));
  }

  Future<bool> _guard(Uri next) async {
    if (!active || _saved) return true;
    if (saving) return false;
    if (!dirty) return true;
    final context = page
        .shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && active && !saving;
  }

  void cancel() {
    if (active && !saving) page.closeAction();
  }

  void changed(String value) {
    _version.value++;
    _issue.value = null;
  }

  void priorityChanged(String? value) {
    if (!saving && value != null && priorities.contains(value)) {
      _priority.value = value;
    }
  }

  void findChoice(String value) => _needle.value = value.trim().toLowerCase();
  void select(Json? row) {
    if (!saving && (row == null || _choices.value.contains(row))) {
      _choice.value = row;
    }
  }

  Future<void> changeKind(String? value) async {
    if (!active ||
        saving ||
        !adding ||
        value == null ||
        !recipients.contains(value)) {
      return;
    }
    _kind.value = value;
    _choice.value = null;
    search.clear();
    _needle.value = '';
    _choices.value = [];
    _issue.value = null;
    _loading.value = needsChoice;
    await runLatestOrNull<void>('options', (task) async {
      if (!needsChoice) return;
      try {
        final values = await page.records.choices(value);
        if (active && !task.isCancelled) _choices.value = values;
      } catch (e) {
        if (active && !task.isCancelled) {
          _issue.value = AnnouncementIssue.options;
          if (e is ApiError && e.status == 401) {
            unawaited(page.session.restore());
          }
        }
      } finally {
        if (active && !task.isCancelled) _loading.value = false;
      }
    }, metadata: privateTask);
  }

  Future<void> save() async {
    if (!valid) return;
    _saving.value = true;
    _issue.value = null;
    final api = page.work.client;
    final ref = {'announcementId': id};
    final fields = {
      'title': title.text.trim(),
      'content': content.text.trim(),
      'priority': priority,
    };
    await runJoin<void>('save', (task) async {
      try {
        await switch (action) {
          AnnouncementAction.create => api.createAnnouncement({
            ...fields,
            'id': id,
            'schoolId': page.work.schoolId,
            'createdBy': page.work.member.actor,
          }),
          AnnouncementAction.edit => api.updateAnnouncement({
            ...ref,
            ...fields,
          }),
          AnnouncementAction.target => api.addTarget({
            ...ref,
            'id': _targetId,
            'targetKind': kind,
            if (needsChoice) 'targetId': choice!['id'],
          }),
          AnnouncementAction.remove => api.removeAnnouncementTarget({
            'announcementTargetId': request.target!['id'],
          }),
          AnnouncementAction.publish => api.publishAnnouncement(ref),
          AnnouncementAction.archive => api.archiveAnnouncement(ref),
          AnnouncementAction.delete => api.removeAnnouncement(ref),
        };
        if (!active || task.isCancelled) return;
        _saved = true;
        page.finished(action, id);
      } catch (e) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (e) {
          ApiError(status: 401 || 403) => AnnouncementIssue.access,
          ApiError(status: 409) => AnnouncementIssue.conflict,
          _ => AnnouncementIssue.save,
        };
        if (e is ApiError && e.status == 401) unawaited(page.session.restore());
      } finally {
        if (!isClosed) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}
