import 'package:edaya_shared/edaya_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists auth cookies on native platforms and guardian UI context.
class SessionStorage extends AuthSessionStorage {
  SessionStorage({this.contextKey, this.prefix = ''});
  final String prefix;
  final String Function()? contextKey;
  String get _activeStudentIdKey =>
      '${prefix}guardian_v2_child::${contextKey?.call() ?? ''}';
  String get _academicYearIdKey => '${prefix}guardian_academic_year_id';

  Future<String?> readActiveStudentId() async {
    final key = _activeStudentIdKey;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<void> writeActiveStudentId(String? studentId) async {
    final key = _activeStudentIdKey;
    final prefs = await SharedPreferences.getInstance();
    if (studentId == null || studentId.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, studentId);
  }

  @override
  Future<void> clearSchoolContext(SharedPreferences prefs) async {
    await super.clearSchoolContext(prefs);
    for (final key in prefs.getKeys()) {
      if (key == _academicYearIdKey ||
          key.startsWith('$_academicYearIdKey::') ||
          key.startsWith('${prefix}guardian_v2_child::')) {
        await prefs.remove(key);
      }
    }
  }
}
