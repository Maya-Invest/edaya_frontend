import 'browser.dart' as browser;
import 'workspace.dart';
import 'json.dart';
import 'school_today.dart';

/// Match selectableAcademicPeriods in Svelte. The Rust catalog supplies the
/// display order and isPublished, mapped to the source "published" status.
List<Json> schoolPeriods(Workspace work) {
  final all = work.periods
      .where((p) => p['schoolId'] == null || p['schoolId'] == work.schoolId)
      .toList();
  final published = all
      .where((p) => p['isPublished'] == true || p['status'] == 'published')
      .toList();
  return published.isEmpty ? all : published;
}

String _key(Workspace work) =>
    'edaya-staff-period:${work.account.id}:${work.schoolId}:${work.yearId}';

/// A selected tab retains its own period. Never copy the selection across
/// schools, users or academic years.
void rememberSchoolPeriod(Workspace work, String? id) {
  if (id != null && !schoolPeriods(work).any((p) => p['id'] == id)) return;
  try {
    browser.writeSession(_key(work), id);
  } catch (_) {
    // Session storage can be unavailable in a private browser tab.
  }
}

Json? schoolPeriod(Workspace work, Uri uri) {
  final choices = schoolPeriods(work);
  String? selected = uri.queryParameters['periodId'];
  if (selected == null) {
    try {
      selected = browser.readSession(_key(work));
    } catch (_) {
      // Fall back to the term the school is in.
    }
  }
  return choices.where((p) => p['id'] == selected).firstOrNull ??
      periodOn(choices, schoolToday(work));
}

/// The term [day] falls in. During a break it is the term that just ended,
/// whose marks and report cards are what people still work on.
Json? periodOn(List<Json> periods, String day) {
  final sorted = [...periods]..sort((a, b) => a.day('startDate').compareTo(b.day('startDate')));
  return sorted
      .lastWhere(
        (p) => p.day('startDate').compareTo(day) <= 0,
        orElse: () => sorted.firstOrNull ?? const {},
      )
      .nonEmpty;
}

extension on Json {
  Json? get nonEmpty => isEmpty ? null : this;
}
