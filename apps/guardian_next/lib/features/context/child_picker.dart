import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/guardian_words.dart';
import '../../design/components/components.dart' hide PersonAvatar;
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../my_students/linked_student.dart';
import 'guardian_choices.dart';
import 'student_context_controller.dart';
import 'pupil_enrollment_years.dart';

Future<void> prepareGuardianContext({
  required AuthClient auth,
  required AppSessionController session,
  required StudentContextController student,
}) async {
  GuardianChoices? verified;
  if (!session.hasSchoolSession && session.isAuthenticated) {
    final account = session.user.value?.id;
    final choices = await loadChildChoices(auth, session);
    if (account != session.user.value?.id) return;
    final choice =
        choices.where((g) => g.children.isNotEmpty).firstOrNull ??
        choices.where((g) => g.data != null).firstOrNull ??
        choices.firstOrNull;
    if (choice != null) {
      final failure = await session.selectProfile(choice.profile);
      if (account != session.user.value?.id) return;
      if (failure != null) throw StateError(failure);
      verified = choice.data;
    }
  }
  await student.initializeFromSession(choices: verified);
}

class ChildSchoolChoices {
  ChildSchoolChoices(this.profile, this.data)
    : children = [...?data?.children]
        ..sort((a, b) => a.fullName.compareTo(b.fullName));
  final SchoolAuthorizationProfile profile;
  final GuardianChoices? data;
  final List<LinkedStudent> children;
  List<Map<String, dynamic>> get years => data?.years ?? const [];
  List<Map<String, dynamic>> get enrollments => data?.enrollments ?? const [];
  String? classFor(String studentId, String? year) {
    final rows =
        enrollments
            .where(
              (e) => e['studentId'] == studentId && e['academicYearId'] == year,
            )
            .toList()
          ..sort(
            (a, b) => (b['enrollmentIndex'] as int).compareTo(
              a['enrollmentIndex'] as int,
            ),
          );
    return rows.firstOrNull?['classLabel'] as String?;
  }
}

List<SchoolAuthorizationProfile> _guardianProfiles(
  AppSessionController session,
) =>
    session.availableProfiles.value.where((p) => p.kind == 'guardian').toList()
      ..sort((a, b) => a.schoolName.compareTo(b.schoolName));

Future<ChildSchoolChoices> _loadSchoolChoice(
  AuthClient auth,
  SchoolAuthorizationProfile profile,
  String? account,
) async {
  final client = createEdayaSchoolClient(
    auth,
    getActorKind: () => 'guardian',
    getActorId: () => profile.actorId,
    getSchoolId: () => profile.schoolId,
    getAcademicYearId: () => null,
  );
  try {
    final data = GuardianChoices.fromJson(
      await client.getGuardianChildChoices({}),
      accountId: account,
    );
    if (data.guardianId != profile.actorId ||
        data.schoolId != profile.schoolId) {
      throw StateError('Guardian profile changed');
    }
    return ChildSchoolChoices(profile, data);
  } catch (_) {
    return ChildSchoolChoices(profile, null);
  }
}

Future<List<ChildSchoolChoices>> loadChildChoices(
  AuthClient auth,
  AppSessionController session,
) => Future.wait([
  for (final profile in _guardianProfiles(session))
    _loadSchoolChoice(auth, profile, session.user.value?.id),
]);

class ChildPicker extends StatelessWidget {
  const ChildPicker({super.key});

  @override
  Widget build(BuildContext context) {
    if (!prototypeIsLive(context)) {
      final store = context.levit.find<MockStore>();
      return SheetBody(
        children: [
          for (final group in store.studentsBySchool) ...[
            SectionHeader(title: group.school.name),
            for (final child in group.students)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: MobileRow(
                    leading: PersonAvatar(
                      name: child.fullName,
                      initials: child.initials,
                    ),
                    title: child.fullName,
                    subtitle: store.selectedYearForSchool(group.school.id),
                    selected: child.id == store.activeStudentId,
                    chevron: false,
                    trailing: child.id == store.activeStudentId
                        ? const _Selected()
                        : null,
                    onTap: () {
                      store.selectStudent(child.id);
                      context.go(_returnPath(context));
                    },
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],
        ],
      );
    }
    return const _LiveChildPicker();
  }
}

// Each school owns its request and retry independently. Changing the active
// child must not dispose the picker during an intentional profile switch.
class _SchoolChoicesController extends LevitController {
  _SchoolChoicesController(this.load);
  final Future<ChildSchoolChoices> Function() load;
  final _status = LxVar<LxStatus<ChildSchoolChoices>>(
    LxIdle(),
    isSensitive: true,
  );
  late final status = _status.asReadable;

  @override
  void onInit() {
    super.onInit();
    unawaited(retry());
  }

  Future<void> retry() async {
    if (isClosed || _status.value.isWaiting) return;
    _status.value = LxWaiting();
    try {
      final group = await load();
      if (!isClosed) _status.value = LxSuccess(group);
    } catch (error, stack) {
      if (!isClosed) _status.value = LxError(error, stack);
    }
  }
}

class _ChildPickerController extends LevitController {
  _ChildPickerController(this.session, this.students);
  final AppSessionController session;
  final StudentContextController students;
  final _busy = LxVar(false);
  final _failed = LxVar(false);
  final _expanded = LxVar<Set<String>>({}, isSensitive: true);
  final _selectedYears = LxVar<Map<String, String>>({}, isSensitive: true);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool expanded(String key) => _expanded.value.contains(key);
  String? selectedYear(String key) => _selectedYears.value[key];

  void toggle(String key) {
    final next = {..._expanded.value};
    if (!next.add(key)) next.remove(key);
    _expanded.value = next;
  }

  void chooseYear(String key, String id) =>
      _selectedYears.value = {..._selectedYears.value, key: id};

  Future<bool> select(
    ChildSchoolChoices group,
    LinkedStudent child,
    String? yearId,
  ) async {
    final account = session.user.value?.id;
    bool valid() =>
        !isClosed &&
        scope?.isClosing != true &&
        !session.isSigningOut.value &&
        account != null &&
        account == session.user.value?.id;
    bool selected() =>
        valid() &&
        session.schoolIdHeader == group.profile.schoolId &&
        session.actorIdHeader == group.profile.actorId;
    if (!valid() || busy || account != group.data?.accountId) return false;
    Levit.batch(() {
      _busy.value = true;
      _failed.value = false;
    });
    students.beginSwitch();
    try {
      if (!selected()) {
        final failure = await session.selectProfile(group.profile);
        if (failure != null) throw StateError(failure);
      }
      if (!selected()) throw StaleWorkspace();
      await students.initializeFromSession(
        preferredStudentId: child.id,
        preferredYearId: yearId,
      );
      if (!selected() ||
          !students.linkedStudentIds.value.contains(child.id) ||
          students.activeStudentId != child.id ||
          (yearId != null && students.activeYearId != yearId)) {
        throw StateError('Selection unavailable');
      }
      return true;
    } catch (_) {
      if (valid()) _failed.value = true;
      return false;
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}

class _LiveChildPicker extends LScopedView<_ChildPickerController> {
  const _LiveChildPicker();
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<_ChildPickerController>(
      () => _ChildPickerController(
        scope.find<AppSessionController>(),
        scope.find<StudentContextController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, _ChildPickerController controller) {
    final session = controller.session;
    final auth = context.levit.find<AuthClient>();
    Future<void> select(
      ChildSchoolChoices group,
      LinkedStudent child, {
      String? yearId,
    }) async {
      final selected = await controller.select(group, child, yearId);
      if (selected && context.mounted) context.go(_returnPath(context));
    }

    final account = session.user.value?.id;
    final profiles = _guardianProfiles(session);
    return SheetBody(
      children: [
        if (controller.busy) const LinearProgressIndicator(),
        if (controller.failed)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              words(
                context,
                'Impossible de sélectionner cet enfant. Réessayez.',
                'Unable to select this child. Try again.',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        for (final profile in profiles)
          LScopedView<_SchoolChoicesController>.put(
            () => _SchoolChoicesController(
              () => _loadSchoolChoice(auth, profile, account),
            ),
            key: ValueKey((account, profile.schoolId, profile.actorId)),
            builder: (context, school) {
              final snapshot = school.status.value;
              final group = snapshot.valueOrNull;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: profile.schoolName),
                  if (snapshot.isWaiting)
                    const LinearProgressIndicator()
                  else if (group?.data == null)
                    TextButton.icon(
                      onPressed: controller.busy ? null : school.retry,
                      icon: const Icon(Icons.refresh),
                      label: Text(words(context, 'Réessayer', 'Retry')),
                    )
                  else if (group!.children.isEmpty)
                    Text(
                      words(context, 'Aucun enfant lié', 'No linked children'),
                    ),
                  if (group != null && !snapshot.isWaiting)
                    for (final child in group.children)
                      LWatch(() {
                        final key =
                            '$account/${profile.schoolId}/${profile.actorId}/${child.id}';
                        final years = pupilEnrollmentYears(
                          group.years,
                          group.enrollments,
                          child.id,
                        );
                        final current = context.levit
                            .find<StudentContextController>();
                        final active =
                            current.activeStudentId == child.id &&
                            session.schoolIdHeader == profile.schoolId &&
                            session.actorIdHeader == profile.actorId;
                        final selected =
                            controller.selectedYear(key) ??
                            (active &&
                                    years.any(
                                      (y) => y['id'] == current.activeYearId,
                                    )
                                ? current.activeYearId
                                : defaultPupilYear(years));
                        final open =
                            controller.expanded(key) && years.length > 1;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                ListTile(
                                  leading: PersonAvatar(
                                    name: child.fullName,
                                    initials: child.initials,
                                    photoUrl: child.photoUrl,
                                  ),
                                  title: Text(child.fullName),
                                  subtitle: Text(
                                    years.isEmpty
                                        ? words(
                                            context,
                                            'Sans inscription',
                                            'No enrollment',
                                          )
                                        : [
                                            group.classFor(child.id, selected),
                                            years
                                                    .where(
                                                      (y) =>
                                                          y['id'] == selected,
                                                    )
                                                    .firstOrNull?['name']
                                                as String?,
                                          ].whereType<String>().join(' · '),
                                  ),
                                  selected: active,
                                  onTap: controller.busy
                                      ? null
                                      : years.length > 1
                                      ? () => controller.toggle(key)
                                      : () => select(
                                          group,
                                          child,
                                          yearId: selected,
                                        ),
                                  trailing: years.length <= 1
                                      ? active
                                            ? const _Selected()
                                            : null
                                      : Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (active) const _Selected(),
                                            IconButton(
                                              key: ValueKey('pupil-years-$key'),
                                              tooltip: words(
                                                context,
                                                'Choisir une année scolaire',
                                                'Choose a school year',
                                              ),
                                              onPressed: controller.busy
                                                  ? null
                                                  : () =>
                                                        controller.toggle(key),
                                              icon: Icon(
                                                open
                                                    ? Icons.expand_less
                                                    : Icons.expand_more,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                                if (open)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      16,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        DropdownButtonFormField<String>(
                                          key: ValueKey((key, selected)),
                                          initialValue: selected,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: words(
                                              context,
                                              'Année scolaire',
                                              'School year',
                                            ),
                                          ),
                                          items: [
                                            for (final year in years)
                                              DropdownMenuItem(
                                                value: year['id'] as String,
                                                child: Text(
                                                  year['name'] as String? ??
                                                      year['id'] as String,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                          onChanged: controller.busy
                                              ? null
                                              : (id) {
                                                  if (id != null) {
                                                    controller.chooseYear(
                                                      key,
                                                      id,
                                                    );
                                                  }
                                                },
                                        ),
                                        const SizedBox(height: 8),
                                        FilledButton(
                                          onPressed: controller.busy
                                              ? null
                                              : () => select(
                                                  group,
                                                  child,
                                                  yearId: selected,
                                                ),
                                          child: Text(
                                            words(
                                              context,
                                              'Appliquer',
                                              'Apply',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
      ],
    );
  }
}

String _returnPath(BuildContext context) {
  final path = GoRouterState.of(context).uri.queryParameters['return'];
  return const [
        '/home',
        '/calendar',
        '/scolarite/progress',
        '/scolarite/notes',
        '/fees',
        '/inbox',
        '/inbox/avis',
        '/child',
      ].contains(path)
      ? path!
      : '/home';
}

class _Selected extends StatelessWidget {
  const _Selected();
  @override
  Widget build(BuildContext context) => Icon(
    Icons.check_circle,
    color: Theme.of(context).colorScheme.primary,
    semanticLabel: words(context, 'Sélectionné', 'Selected'),
  );
}
