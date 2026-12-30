import 'dart:async';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../design/components/class_badge.dart';
import '../design/components/sheet_body.dart';
import '../di/prototype_module.dart';
import '../features/context/academic_year_controller.dart';
import '../features/context/teacher_context_controller.dart';
import '../features/context/teacher_workspace_catalog.dart';
import 'words.dart';
import 'workspace_navigation.dart';

enum _PickerFailure { profile, assignment }

// Selection may intentionally outlive the previous assignment. The account,
// profile and selected assignment are checked at the points that commit it.
class ClassContextPickerController extends LevitController {
  ClassContextPickerController(
    this.auth,
    this.session,
    this.teacher,
    this.year,
    this.initialize,
  );
  final AuthClient auth;
  final AppSessionController session;
  final TeacherContextController teacher;
  final AcademicYearController year;
  final Future<void> Function(TeacherSchoolChoices, String) initialize;
  final _choices = LxVar<LxStatus<List<TeacherSchoolChoices>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final choices = _choices.asReadable;
  final _switching = LxVar(false);
  bool get switching => _switching.value;
  final _error = LxVar<Object?>(null, isSensitive: true);
  Object? get error => _error.value;
  bool get _active =>
      !isClosed && scope?.isClosing != true && !session.isSigningOut.value;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    if (!_active || _choices.value.isWaiting) return;
    final account = session.user.value?.id;
    _choices.value = LxWaiting();
    try {
      final rows = await loadTeacherSchoolChoices(auth, session, teacher, year);
      if (_active && account == session.user.value?.id) {
        _choices.value = LxSuccess(rows);
      }
    } catch (error, stack) {
      if (_active && account == session.user.value?.id) {
        _choices.value = LxError(error, stack);
      }
    }
  }

  Future<bool> select(
    TeacherSchoolChoices school,
    TeacherAssignmentOption option,
  ) async {
    if (switching || !_active) return false;
    Levit.batch(() {
      _switching.value = true;
      _error.value = null;
    });
    try {
      final preview = school.catalog;
      if (preview == null ||
          preview.workspace.account != session.user.value?.id) {
        throw _PickerFailure.profile;
      }
      bool selected() =>
          _active &&
          session.user.value?.id == preview.workspace.account &&
          session.schoolIdHeader == school.profile.schoolId &&
          session.actorIdHeader == school.profile.actorId;
      if (!selected()) {
        year.clearSelection();
        final failure = await session.selectProfile(school.profile);
        if (failure != null) throw StateError(failure);
        if (!selected()) throw _PickerFailure.profile;
        await initialize(school, option.id);
      } else if (teacher.activeAssignmentId.value != option.id ||
          !identical(teacher.catalog, preview) ||
          !preview.fresh ||
          teacher.loadFailed.value) {
        await teacher.reloadContext(
          preview: preview,
          preferredAssignment: option.id,
        );
      }
      if (!selected()) throw _PickerFailure.profile;
      if (teacher.loadFailed.value) {
        throw StateError(teacher.errorMessage.value);
      }
      if (teacher.catalog?.workspace != preview.workspace ||
          !teacher.assignments.value.any((a) => a.id == option.id)) {
        unawaited(load());
        throw _PickerFailure.assignment;
      }
      if (teacher.activeAssignmentId.value != option.id) {
        await teacher.selectAssignment(option.id);
      }
      if (!selected() || teacher.activeAssignmentId.value != option.id) {
        throw _PickerFailure.assignment;
      }
      return true;
    } catch (error) {
      if (_active) _error.value = error;
      return false;
    } finally {
      if (!isClosed) _switching.value = false;
    }
  }
}

class ClassContextPicker extends LScopedView<ClassContextPickerController> {
  const ClassContextPicker({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ClassContextPickerController>(
      () => ClassContextPickerController(
        scope.find<AuthClient>(),
        scope.find<AppSessionController>(),
        scope.find<TeacherContextController>(),
        scope.find<AcademicYearController>(),
        (school, id) => initializeTeacherAuthenticatedContext(
          scope,
          findEligibleSchool: false,
          preview: school.catalog,
          preferredAssignment: id,
        ),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    ClassContextPickerController controller,
  ) {
    final session = controller.session;
    final teacher = controller.teacher;
    final switching = controller.switching;
    final snapshot = controller.choices.value;
    final error = switch (controller.error) {
      null => null,
      _PickerFailure.profile => context.tr.thisProfileIsNoLongerAvailable,
      _PickerFailure.assignment => context.tr.thisAssignmentIsNoLongerAvailable,
      StateError(:final message) => message,
      final other => '$other',
    };
    Future<void> select(
      TeacherSchoolChoices school,
      TeacherAssignmentOption option,
    ) async {
      final router = GoRouter.of(context);
      final owner = GoRouterState.of(context).uri.path;
      final sameSchool = session.schoolIdHeader == school.profile.schoolId;
      if (!await controller.select(school, option) || !context.mounted) return;
      final current = context.levit.findOrNull<WorkspaceContext>()?.capture();
      await closeWorkspaceSheet(context);
      if (current?.call() == false) return;
      final page = '/classes/${Uri.encodeComponent(option.classGroupId)}';
      if (owner == '/evaluations/context') {
        router.replace<void>('/evaluations');
      } else if (owner == '/home/context') {
        // Another school starts on its own Home.
        if (sameSchool) unawaited(router.push<void>(page));
      } else if (owner.startsWith('/classes/')) {
        router.replace<void>(page);
      }
    }

    return SheetBody(
      children: [
        if (snapshot.isWaiting || switching)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(),
          ),
        if (snapshot.hasError)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Vos classes sont indisponibles.',
              'Your classes are unavailable.',
            ),
            action: context.tr.retry,
            onAction: controller.load,
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MobileNote(
              tone: MobileTone.error,
              icon: Icons.error_outline,
              text: error,
            ),
          ),
        for (final school
            in snapshot.valueOrNull ?? <TeacherSchoolChoices>[]) ...[
          MobileSectionTitle(
            title: [school.profile.schoolName, ?school.yearLabel].join(' · '),
          ),
          if (school.error != null)
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: school.error!,
              action: context.tr.retry,
              onAction: switching ? null : controller.load,
            )
          else if (school.options.isEmpty)
            MobileNote(
              icon: Icons.groups_outlined,
              text: context.tr.noAssignmentsAvailable,
            )
          else
            MobileRows(
              children: [
                for (final option in school.options)
                  Builder(
                    builder: (context) {
                      final active =
                          session.schoolIdHeader == school.profile.schoolId &&
                          teacher.activeAssignmentId.value == option.id;
                      return MobileRow(
                        key: ValueKey('choose-${option.id}'),
                        leading: ClassBadge(option.classLabel, spoken: false),
                        title: option.classLabel,
                        subtitle: [
                          if (option.classSubjectId != null)
                            option.subjectLabel,
                          if (option.isHomeroom) context.tr.homeroomTeacher,
                        ].join(' · '),
                        selected: active,
                        chevron: false,
                        trailing: active
                            ? Icon(
                                Icons.check_circle,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                        onTap: switching ? null : () => select(school, option),
                      );
                    },
                  ),
              ],
            ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
