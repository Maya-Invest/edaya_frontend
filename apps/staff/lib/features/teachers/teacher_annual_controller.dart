import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_form.dart';
import 'teacher_fields.dart';

typedef AnnualData = ({Json? record, Map<String, String> labels});

class TeacherAnnualController extends ReadController<AnnualData>
    with TeacherForm {
  TeacherAnnualController(this.profile) : super(profile.session, profile.work);
  @override
  final TeacherProfileController profile;
  bool get canWrite => active && profile.admin && work.yearId != null;
  bool get deleting =>
      canWrite &&
      profile.action == 'remove-annual-profile' &&
      data?.record != null;
  bool get editing => canWrite && profile.action == 'edit-annual-profile';
  late final hours = own(TextEditingController());
  late final label = own(TextEditingController());
  final _period = LxVar('unspecified');
  String get period => _period.value;
  final _ids = LxVar<Set<String>>({}, isSensitive: true);
  Set<String> get ids => _ids.value;
  String get disciplines => ids.map((k) => data?.labels[k] ?? k).join(', ');
  final _invalid = LxVar(false);
  bool get invalid => _invalid.value;
  Set<String> get initial => {
    ...((data?.record?['disciplineIds'] ?? []) as List).cast<String>(),
  };
  String get initialHours => data?.record?['declaredHours']?.toString() ?? '';
  String get initialPeriod => data?.record?['hoursPeriod'] ?? 'unspecified';
  String get initialLabel => data?.record?['hoursPeriodLabel'] ?? '';
  @override
  bool get dirty =>
      editing &&
      data != null &&
      (hours.text != initialHours ||
          label.text != initialLabel ||
          period != initialPeriod ||
          initial.length != ids.length ||
          !initial.containsAll(ids));
  void choose(String? next) {
    if (next != null && !saving && editing && periodKeys.contains(next)) {
      _period.value = next;
    }
  }

  void toggle(String key) {
    if (!editing || saving || data?.labels[key] == null) return;
    _ids.value = ids.contains(key) ? ({...ids}..remove(key)) : {...ids, key};
  }

  @override
  Future<AnnualData> read(LevitTaskContext task) async {
    final id = profile.id, school = work.schoolId, year = work.yearId;
    if (year == null || !active) throw ApiError(403, null);
    final results = await Future.wait([
      work.client.teacherAcademicYearProfiles.listAll({
        'teacherId': id,
        'schoolId': school,
        'academicYearId': year,
      }),
      work.client.academicDisciplines.listAll({'schoolId': school}),
    ]);
    task.throwIfCancelled();
    final record = results.first
        .where(
          (r) =>
              r['teacherId'] == id &&
              r['schoolId'] == school &&
              r['academicYearId'] == year,
        )
        .firstOrNull;
    if (!active) throw ApiError(403, null);
    final selected = ((record?['disciplineIds'] ?? []) as List)
        .cast<String>()
        .toSet();
    _ids.value = selected;
    hours.text = record?['declaredHours']?.toString() ?? '';
    label.text = record?['hoursPeriodLabel'] ?? '';
    _period.value = record?['hoursPeriod'] ?? 'unspecified';
    return (
      record: record,
      labels: {
        for (final d in results.last)
          if (d['schoolId'] == school &&
              (d['isActive'] != false || selected.contains(d['id'])))
            d['id'] as String: d['name'] as String,
      },
    );
  }

  void submit() {
    if (!canWrite || data == null || (!editing && !deleting)) return;
    final text = hours.text.trim().replaceAll(',', '.');
    final value = num.tryParse(text);
    _invalid.value =
        editing &&
        (text.isNotEmpty && (value == null || !value.isFinite || value < 0) ||
            period == 'other' && label.text.trim().isEmpty);
    if (invalid) return;
    commit(() async {
      if (deleting) {
        await work.client.removeTeacherAcademicYearProfile({
          'id': data!.record!['id'],
        });
      } else {
        await work.client.upsertTeacherAcademicYearProfile({
          'teacherId': profile.id,
          'academicYearId': work.yearId,
          'disciplineIds': ids.toList(),
          'declaredHours': value,
          'hoursPeriod': period,
          'hoursPeriodLabel': period == 'other' ? label.text.trim() : null,
        });
      }
    });
  }
}
