import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'subject_catalog.dart';

/// Both legacy model addresses now lead to the grade's subject modules.
Uri reportSubjectLink(Uri source) {
  final level = source.queryParametersAll['gradeLevel']?.firstOrNull;
  return Uri(
    path: subjectPath,
    queryParameters: level == null || level.isEmpty
        ? null
        : {'gradeLevel': level},
  );
}

Uri subjectLevelDestination(Uri source, List<Json> grades) {
  final value = source.pathSegments.elementAtOrNull(4);
  final search = source.queryParametersAll['q']?.firstOrNull?.trim();
  final grade = value == null
      ? null
      : grades
            .where((row) => row['id'] == value || row['name'] == value)
            .firstOrNull;
  final fields = <String, String>{
    if (search != null && search.isNotEmpty) 'q': search,
    if (grade != null) 'gradeLevel': grade['id'],
  };
  return Uri(
    path: subjectPath,
    queryParameters: fields.isEmpty ? null : fields,
  );
}

class SubjectLevelController extends ReadController<Uri> {
  SubjectLevelController(this.shell, this.source)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final Uri source;
  static bool handles(Uri uri) =>
      const {'R067', 'R067D'}.contains(WorkspaceNavigation.resolve(uri)?.id);
  @override
  bool get canLoad =>
      current &&
      shell.router.address == source &&
      work.account.id == session.account?.id &&
      work.grants.schoolId == work.schoolId &&
      work.grants.actorId == work.member.actor &&
      work.can('WORKSPACE_ACCESS') &&
      WorkspaceLink.structure.allows(work.can);
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => data, isSensitive: true), (
      target,
    ) {
      if (target == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (canLoad && data == target) shell.router.replace(target.toString());
      });
    });
  }

  @override
  Future<Uri> read(LevitTaskContext task) async {
    final levels = source.pathSegments.length < 5
        ? const <Json>[]
        : await work.client.gradeLevels.listAll({'schoolId': work.schoolId});
    final ids = <String>{};
    for (final row in levels) {
      final id = row['id'];
      if (row['schoolId'] != work.schoolId ||
          id is! String ||
          id.isEmpty ||
          !ids.add(id)) {
        throw const FormatException('Invalid grade level');
      }
    }
    return subjectLevelDestination(source, levels);
  }
}

class SubjectLevelLink extends LScopedView<SubjectLevelController> {
  const SubjectLevelLink(this.source, {super.key});
  final Uri source;
  @override
  List<Object?> get args => [source];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SubjectLevelController(scope.find<AppShellController>(), source),
    );
  }

  @override
  Widget buildView(BuildContext context, SubjectLevelController controller) {
    if (!controller.canLoad) {
      return Center(child: Text(context.t('Accès refusé.', 'Access denied.')));
    }
    return result(
      context,
      controller,
      (_) => const Center(child: CircularProgressIndicator()),
    );
  }
}
