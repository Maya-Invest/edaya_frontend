import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'subject_catalog.dart';
import 'subject_service.dart';

/// Resolve a direct link before the level selector normalizes the URL.
class SubjectLinkController extends ReadController<String> {
  SubjectLinkController(this.shell, this.id) : super(shell.session, shell.work);
  final AppShellController shell;
  final String id;
  static String? subjectId(Uri uri) =>
      const {'R065', 'R066'}.contains(WorkspaceNavigation.resolve(uri)?.id)
      ? uri.pathSegments.elementAtOrNull(3)
      : null;
  bool get redirecting =>
      data != null &&
      WorkspaceNavigation.resolve(shell.router.address)?.id == 'R065';
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => redirecting), (active) {
      if (!active) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!current ||
            !redirecting ||
            !canLoad ||
            subjectId(shell.router.address) != id) {
          return;
        }
        shell.router.replace(
          progressionLink(shell.router.address, data!).toString(),
        );
      });
    });
  }

  @override
  bool get canLoad =>
      current &&
      work.yearId != null &&
      work.account.id == session.account?.id &&
      work.member.actor == work.grants.actorId &&
      work.schoolId == work.grants.schoolId &&
      work.can('WORKSPACE_ACCESS') &&
      WorkspaceLink.structure.allows(work.can) &&
      (work.can('ACADEMIC_PROGRAM_READ') ||
          work.can('ACADEMIC_PROGRAM_MANAGE')) &&
      id.isNotEmpty;
  @override
  Future<String> read(LevitTaskContext task) async {
    if (!canLoad) throw ApiError(403, null);
    final row = await work.client.subjects.get(id);
    final key = row['gradeLevelId'];
    if (key is! String ||
        key.isEmpty ||
        row['id'] != id ||
        row['schoolId'] != work.schoolId ||
        row['academicYearId'] != work.yearId) {
      throw ApiError(404, null);
    }
    final service = SubjectService(work, key);
    if (!service.inspect || !service.readable) throw ApiError(403, null);
    return key;
  }

  void back() {
    if (!current) return;
    final uri = shell.router.address;
    final params = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere((key, _) => key.startsWith('modal'));
    shell.router.replace(
      uri.replace(path: subjectPath, queryParameters: params).toString(),
    );
  }
}

Uri progressionLink(Uri source, String level) {
  final params = Map<String, dynamic>.of(source.queryParametersAll)
    ..removeWhere(
      (key, _) => const {
        'tab',
        'modal',
        'modalTarget',
        'modalStep',
        'modalTab',
        'task',
        'taskTarget',
        'taskStep',
        'taskPanel',
      }.contains(key),
    )
    ..['gradeLevel'] = level;
  return source.replace(
    pathSegments: ['', ...source.pathSegments.take(4), 'progression'],
    queryParameters: params,
  );
}
