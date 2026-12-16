import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/subject_catalog/subject_service.dart';
import 'class_teaching_controller.dart';
import 'teaching_subject.dart';

class TaughtChapter {
  TaughtChapter(Json definition, Json? link)
    : id = definition['id'],
      title = (definition['name'] as String).trim(),
      sequence = definition['sequenceOrder'] ?? 0,
      description = (definition['description'] as String?)?.trim(),
      hours = definition['estimatedHours'],
      status = link?['status'] ?? 'not_started';
  final String id, title, status;
  final String? description;
  final num? hours;
  final int sequence;
  bool get hasDescription =>
      description != null &&
      description!.isNotEmpty &&
      description!.toLowerCase() != title.toLowerCase();
}

class TeachingProgressionController
    extends ReadController<List<TaughtChapter>> {
  TeachingProgressionController(this.page, this.item)
    : super(page.session, page.work);
  final ClassTeachingController page;
  final TeachingSubject item;
  @override
  bool get canLoad =>
      current &&
      page.canLoad &&
      page.tab == 'progression' &&
      page.selected == item;
  bool get manage =>
      canLoad &&
      page.canEditSubject &&
      SubjectService(work, page.data!.group.grade).manageChapters;
  int get done =>
      data!.where((chapter) => chapter.status == 'completed').length;
  int get ongoing =>
      data!.where((chapter) => chapter.status == 'in_progress').length;
  @override
  Future<List<TaughtChapter>> read(LevitTaskContext task) async {
    final (chapters, links) = await (
      work.client.subjectMatters.listAll({'subjectId': item.subjectId}),
      work.client.classSubjectMatters.listAll({'classSubjectId': item.id}),
    ).wait;
    final progress = {
      for (final link in links)
        if (link['classSubjectId'] == item.id) link['subjectMatterId']: link,
    };
    return [
      for (final c in chapters)
        if (c['subjectId'] == item.subjectId)
          TaughtChapter(c, progress[c['id']]),
    ]..sort((a, b) => a.sequence.compareTo(b.sequence));
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (data, requested), isSensitive: true),
      (pair) {
        if (pair.$1 == null || pair.$2 == null) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (canLoad && requested == pair.$2) edit(pair.$2!, target);
        });
      },
    );
  }

  String? get requested =>
      const {
        'edit-chapter',
        'add-chapter',
        'delete-chapter',
      }.contains(page.modal)
      ? page.modal
      : null;
  TaughtChapter? get target => data
      ?.where((c) => c.id == page.uri.queryParameters['modalTarget'])
      .firstOrNull;
  void edit(String action, [TaughtChapter? chapter]) {
    if (!manage ||
        data == null ||
        page.busy ||
        !const {
          'edit-chapter',
          'delete-chapter',
          'add-chapter',
        }.contains(action)) {
      return;
    }
    if (action == 'add-chapter'
        ? chapter != null
        : chapter == null || !data!.contains(chapter)) {
      return;
    }
    page.shell.router.open(
      Uri(
        pathSegments: [
          '',
          'configuration',
          'structure',
          'subjects',
          item.subjectId,
          'progression',
        ],
        queryParameters: {
          'gradeLevel': page.data!.group.grade,
          'modal': action,
          'fromTeaching': page.uri.toString(),
          if (chapter != null) 'modalTarget': chapter.id,
        },
      ),
    );
  }
}
