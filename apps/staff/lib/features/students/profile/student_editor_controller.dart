import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/guardians/guardian_fields.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../student_fields.dart';
import 'student_profile_controller.dart';

enum ProfileIssue { invalid, denied, conflict, failed }

class StudentEditorController extends ReadController<Json> {
  StudentEditorController(this.profile, this.mode)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  final String mode;
  late final id = profile.id;
  late final person = profile.data!;
  late final target = profile.target;
  bool get active =>
      current &&
      profile.active &&
      profile.action == mode &&
      profile.target == target;
  final fields = <String, TextEditingController>{};
  final _options = LxVar<Json>({}, isSensitive: true);
  Json get options => _options.value;
  final _busy = LxVar(false), _dirty = LxVar(false);
  final _issue = LxVar<ProfileIssue?>(null);
  final _invalid = LxVar(<String>{});
  final _drops = LxVar<List<Json>>([], isSensitive: true);
  List<Json> get drops => _drops.value;
  bool get busy => _busy.value;
  bool get dirty => _dirty.value;
  ProfileIssue? get issue => _issue.value;
  bool invalid(String key) => _invalid.value.contains(key);
  bool _saved = false;
  String _request = newUuid();
  String? _instant;
  String get instant => _instant ??= DateTime.now().toUtc().toIso8601String();
  List<String> get visibilities => [
    'staff',
    if (work.grants.grants.any((g) => g.source == GrantSource.owner) ||
        data?['visibility'] == 'admin_only')
      'admin_only',
    'guardian_visible',
  ];
  @override
  void onInit() {
    super.onInit();
    final router = profile.directory.shell.router;
    own(
      router.guardExit((next) async {
        if (!active || _saved || next == router.address) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !busy;
      }),
    );
  }

  void changed() {
    if (!active || busy) return;
    _dirty.value = true;
    _request = newUuid();
    _instant = null;
    _invalid.value = {};
    _issue.value = null;
  }

  void choose(String key, dynamic value) {
    if (!active || busy) return;
    changed();
    if (key == 'classGroupId') _drops.value = [];
    _options.value = {
      ...options,
      key: value,
      if (key == 'classGroupId') 'acknowledge': false,
    };
  }

  void cancel() {
    if (active && !busy) profile.open(null);
  }

  String? text(String key) {
    final v = fields[key]?.text.trim();
    return v == null || v.isEmpty ? null : v;
  }

  String? date(String key, String language) {
    final raw = text(key);
    if (raw == null) return null;
    final iso = SchoolDates.input(raw, language);
    return SchoolDates.parse(iso) == null ? null : '${iso}T00:00:00.000Z';
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    final api = work.client;
    final query = {'studentId': id, 'schoolId': work.schoolId};
    Json initial = {};
    Json options = {};
    List<String> keys = [];
    switch (mode) {
      case 'edit-profile':
        initial = {
          ...person,
          'birthdate': person['birthDate']?.toString().split('T').first,
          'enrollmentDate': person['enrollmentDate']
              ?.toString()
              .split('T')
              .first,
        };
        keys = [
          'firstName',
          'lastName',
          'birthdate',
          ...studentIdentityFields.where((k) => k != 'gender'),
        ];
        options = {'gender': person['gender']};
      case 'correct-identifier':
        initial = person;
        keys = ['identifier'];
      case 'change-status':
        options = {'status': person['status']};
      case 'change-class':
        final history = await profile.history();
        if (!active) throw ApiError(403, null);
        task.throwIfCancelled();
        final activeRow = history
            .where(
              (e) =>
                  e['academicYearId'] == work.yearId && e['status'] == 'active',
            )
            .firstOrNull;
        final classes = await api.classGroups.listAll({
          'schoolId': work.schoolId,
          'academicYearId': work.yearId,
        });
        initial = {
          'placement': activeRow,
          'classes': [
            for (final c in classes)
              if (c['schoolId'] == work.schoolId &&
                  c['academicYearId'] == work.yearId &&
                  c['id'] != activeRow?['classGroupId'] &&
                  work.forStudent('ENROLLMENT_MANAGE', id, c['id']))
                c,
          ],
        };
        keys = ['effectiveAt'];
      case 'edit-health':
        initial =
            profile
                .checked(await api.studentHealthProfiles.listAll(query))
                .firstOrNull ??
            {};
        keys = ['allergies', 'emergencyProtocols'];
        options = {'bloodType': initial['bloodType']};
      case 'edit-note':
      case 'note':
        if (mode == 'edit-note') {
          final r = await api.getStudentNotesWithAuthors({
            'studentId': id,
            'includeAuthors': false,
          }, abortTrigger: task.cancelled);
          initial =
              profile
                  .checked(r['notes'])
                  .where((n) => n['id'] == target)
                  .firstOrNull ??
              (throw ApiError(404, null));
        }
        keys = ['title', 'body'];
        options = {
          'category': initial['category'] ?? 'work',
          'visibility': initial['visibility'] ?? 'staff',
        };
      case 'review-photo':
        initial =
            profile
                .checked(
                  await api.studentPhotoSubmissions.listAll({
                    ...query,
                    'status': 'pending',
                  }),
                )
                .where((r) => r['id'] == target && r['status'] == 'pending')
                .firstOrNull ??
            (throw ApiError(404, null));
        keys = ['rejectionReason'];
        options = {'decision': 'approve'};
      case 'link-guardian':
      case 'guardian-relationship':
        final result = await api.getStudentContacts({
          'studentId': id,
        }, abortTrigger: task.cancelled);
        final links = profile.checked(result['links']);
        final edited = mode == 'guardian-relationship';
        final existing = edited
            ? links.where((l) => l['guardianId'] == target).firstOrNull
            : null;
        if (edited && existing == null) throw ApiError(404, null);
        final List<Json> guardians = [];
        if (edited) {
          guardians.addAll(
            rows(
              result['guardians'],
            ).where((g) => g['schoolId'] == work.schoolId && g['id'] == target),
          );
        } else {
          final linked = links.map((l) => l['guardianId']).toSet();
          var offset = 0;
          while (active) {
            final page = await api.getGuardianDirectory({
              'offset': offset,
              'limit': 100,
            }, abortTrigger: task.cancelled);
            task.throwIfCancelled();
            final people = rows(page['guardiansRaw']);
            guardians.addAll(
              people.where(
                (g) =>
                    g['schoolId'] == work.schoolId && !linked.contains(g['id']),
              ),
            );
            offset += people.length;
            if (people.isEmpty || offset >= page['total']) break;
          }
        }
        final priorities = links
            .where((l) => l['guardianId'] != existing?['guardianId'])
            .map((l) => l['emergencyContactPriority'])
            .whereType<int>()
            .toSet();
        initial = {
          ...?existing,
          'guardians': guardians,
          'priorities': [
            for (var i = 1; i <= 5; i++)
              if (!priorities.contains(i)) i,
          ],
        };
        options = {
          'guardianId': existing?['guardianId'],
          'relationship': existing?['relationship'] ?? 'parent',
          for (final key in linkFlags)
            key: existing?[key] ?? key.startsWith('receives'),
          'emergencyContactPriority': existing?['emergencyContactPriority'],
        };
        keys = linkDetails.skip(1).toList();
    }
    if (!active) throw ApiError(403, null);
    task.throwIfCancelled();
    for (final key in keys) {
      fields[key] = own(TextEditingController(text: initial[key]));
    }
    _options.value = options;
    return initial;
  }

  Future<void> _move(String language) async {
    final api = work.client;
    final next = options['classGroupId'];
    if (!rows(data!['classes']).any((c) => c['id'] == next)) {
      throw ApiError(422, null);
    }
    final Json? placement = data!['placement'];
    final nextId = 'enr-$id-$_request';
    if (placement == null) {
      await api.enrollStudent({
        'id': nextId,
        'studentId': id,
        'classGroupId': next,
        'createdAt': instant,
      });
      return;
    }
    final subjectData = await api.getStudentSubjectEnrollments({
      'studentId': id,
    });
    if (!active) return;
    final destination = await api.classSubjects.listAll({'classGroupId': next});
    if (!active) return;
    final now = DateTime.now().toUtc();
    bool future(dynamic v) =>
        v is String && DateTime.tryParse(v)?.isAfter(now) == true;
    final chosen = rows(subjectData['enrollments'])
        .where(
          (e) =>
              e['studentClassEnrollmentId'] == placement['id'] &&
              e['deletedAt'] == null &&
              (e['endedAt'] == null || future(e['endedAt'])) &&
              (e['scope'] == 'annual' ||
                  rows(e['periods']).any((p) => future(p['endsAt']))),
        )
        .map((e) => e['classSubjectId'])
        .toSet();
    final unavailable = rows(subjectData['offerings'])
        .where(
          (s) =>
              chosen.contains(s['id']) &&
              s['isOptional'] == true &&
              !destination.any(
                (o) =>
                    o['subjectId'] == s['subjectId'] && o['isOffered'] == true,
              ),
        )
        .toList();
    final previous = drops.map((s) => s['subjectId']).toSet();
    _drops.value = unavailable;
    if (unavailable.isNotEmpty &&
        (options['acknowledge'] != true ||
            unavailable.any((o) => !previous.contains(o['subjectId'])))) {
      _options.value = {...options, 'acknowledge': false};
      throw ApiError(422, null);
    }
    await api.transferStudent({
      'enrollmentId': placement['id'],
      'nextEnrollmentId': nextId,
      'nextClassGroupId': next,
      'acknowledgedDroppedSubjectIds': [
        for (final o in unavailable) o['subjectId'],
      ],
      'effectiveAt': date('effectiveAt', language) ?? instant,
    });
  }

  Future<void> save(String language) async {
    if (!active || busy || data == null || _saved) return;
    final invalid = {
      for (final key in ['firstName', 'lastName', 'body'])
        if (fields.containsKey(key) && text(key) == null) key,
      if (options['decision'] == 'reject' && text('rejectionReason') == null)
        'rejectionReason',
      for (final key in ['birthdate', 'enrollmentDate', 'effectiveAt'])
        if (text(key) != null && date(key, language) == null) key,
      if (mode == 'correct-identifier' &&
          text('identifier') != null &&
          !RegExp(
            r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$',
          ).hasMatch(text('identifier')!))
        'identifier',
      if (mode == 'change-class' && options['classGroupId'] == null)
        'classGroupId',
      if (mode == 'link-guardian' && options['guardianId'] == null)
        'guardianId',
    };
    _invalid.value = invalid;
    if (invalid.isNotEmpty) {
      _issue.value = ProfileIssue.invalid;
      return;
    }
    _busy.value = true;
    _issue.value = null;
    final api = work.client;
    try {
      switch (mode) {
        case 'edit-profile':
          await api.updateStudentProfile({
            'studentId': id,
            'firstName': text('firstName'),
            'lastName': text('lastName'),
            for (final key in studentIdentityFields)
              if (key != 'gender' &&
                  key != 'enrollmentDate' &&
                  text(key) != person[key])
                key: text(key),
            if (options['gender'] != person['gender'])
              'gender': options['gender'],
            if (text('birthdate') != data!['birthdate'])
              'birthDate': date('birthdate', language),
            if (text('enrollmentDate') != data!['enrollmentDate'])
              'enrollmentDate': date('enrollmentDate', language),
          });
        case 'correct-identifier':
          await api.correctHumanIdentifier({
            'group': 'students',
            'entityId': id,
            'expectedIdentifier': person['identifier'],
            'identifier': text('identifier')?.toUpperCase(),
            'requestId': _request,
          });
        case 'change-status':
          if (!['active', 'inactive', 'archived'].contains(options['status'])) {
            throw ApiError(422, null);
          }
          await api.updateStudentStatus({
            'studentId': id,
            'status': options['status'],
          });
        case 'change-class':
          await _move(language);
        case 'edit-health':
          await api.upsertStudentHealthProfile({
            'studentId': id,
            'id': data!['id'] ?? 'shp-$id',
            'bloodType': options['bloodType'],
            'allergies': text('allergies'),
            'emergencyProtocols': text('emergencyProtocols'),
          });
        case 'note':
        case 'edit-note':
          final note = {
            'title': text('title'),
            'category': options['category'],
            'body': text('body'),
            'visibility': options['visibility'],
          };
          if (!visibilities.contains(options['visibility'])) {
            throw ApiError(403, null);
          }
          if (mode == 'note') {
            await api.createStudentNote({
              'id': 'note-$id-$_request',
              'studentId': id,
              ...note,
            });
          } else {
            await api.updateStudentNote({'noteId': target, ...note});
          }
        case 'review-photo':
          await api.reviewStudentPhoto({
            'requestId': _request,
            'submissionId': target,
            'expectedVersion': data!['version'],
            'decision': options['decision'],
            if (options['decision'] == 'reject')
              'rejectionReason': text('rejectionReason'),
          });
        case 'link-guardian':
        case 'guardian-relationship':
          if (!rows(
            data!['guardians'],
          ).any((g) => g['id'] == options['guardianId'])) {
            throw ApiError(403, null);
          }
          final payload = {
            'studentId': id,
            ...options,
            'contactRestrictions': text('contactRestrictions'),
            'notes': text('notes'),
          };
          if (mode == 'link-guardian') {
            await api.linkGuardianToStudent({
              'id': 'gl-${options['guardianId']}-$id',
              'createdAt': instant,
              ...payload,
            });
          } else {
            await api.updateGuardianStudentLink(payload);
          }
        default:
          return;
      }
      if (!active) return;
      _saved = true;
      profile.saved(moved: mode == 'change-class');
    } catch (e) {
      if (active) {
        _issue.value = switch (e) {
          ApiError(status: 401 || 403) => ProfileIssue.denied,
          ApiError(status: 409) => ProfileIssue.conflict,
          ApiError(status: 400 || 422) => ProfileIssue.invalid,
          _ => ProfileIssue.failed,
        };
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}
