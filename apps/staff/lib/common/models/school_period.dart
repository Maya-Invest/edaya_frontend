import 'package:edaya_staff/services/stub.dart'
    if (dart.library.js_interop) 'package:edaya_staff/services/browser.dart'
    as browser;
import 'workspace.dart';
import 'record.dart';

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
      // Fall back to the final selectable period.
    }
  }
  return choices.where((p) => p['id'] == selected).firstOrNull ??
      choices.lastOrNull;
}
