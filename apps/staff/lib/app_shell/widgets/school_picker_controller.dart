import 'dart:async';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/models/record.dart';

class SchoolPickerController extends LevitController with LevitTasksMixin {
  SchoolPickerController(this.session, this.active);
  final StaffSession session;
  final Workspace active;
  late final _member = own(LxVar(active.member, isSensitive: true));
  Membership get member => _member.value;
  late final _year = own(LxVar(active.yearId, isSensitive: true));
  String? get year => _year.value;
  List<Json>? get options => switch (years) {
    LxSuccess<List<Json>>(:final value) => value,
    _ => null,
  };
  SchoolSelection? get selection {
    final available = options;
    if (available == null ||
        active != session.work ||
        (member == active.member && year == active.yearId) ||
        (available.isNotEmpty && !available.any((y) => y['id'] == year))) {
      return null;
    }
    return (member: member, year: year);
  }

  void selectMember(Membership? next) {
    if (next != null) unawaited(preview(next));
  }

  void chooseYear(String? id) => _year.value = id;
  final _years = LxVar<LxStatus<List<Json>>>(LxWaiting(), isSensitive: true);
  LxStatus<List<Json>> get years => _years.value;
  @override
  void onInit() {
    super.onInit();
    unawaited(preview(active.member));
  }

  Future<void> preview(Membership next) async {
    _member.value = next;
    chooseYear(null);
    _years.value = LxWaiting();
    await runLatestOrNull<void>('years', (task) async {
      try {
        final catalog = await session.client(next).getAcademicContext({
          'schoolId': next.school,
        });
        if (task.isCancelled || isClosed || active != session.work) return;
        final options = yearsFor(catalog, next);
        chooseYear(
          options
                  .where(
                    (y) => y['id'] == active.yearId && active.member == next,
                  )
                  .firstOrNull?['id'] ??
              options.singleOrNull?['id'],
        );
        _years.value = LxSuccess(options);
      } catch (e, st) {
        if (!task.isCancelled && !isClosed && session.work == active) {
          _years.value = LxError(e, st);
        }
      }
    }, metadata: privateTask);
  }
}
