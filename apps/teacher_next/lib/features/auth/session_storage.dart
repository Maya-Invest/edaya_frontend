import 'package:edaya_shared/edaya_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage extends AuthSessionStorage {
  SessionStorage({this.prefix = ''});
  final String prefix;
  String get _academicYearIdKey => '${prefix}teacher_academic_year_id';
  String get _assignmentIdKey => '${prefix}teacher_assignment_id';

  @override
  Future<void> clearSchoolContext(SharedPreferences prefs) async {
    await super.clearSchoolContext(prefs);
    for (final key in prefs.getKeys()) {
      if (key == _academicYearIdKey ||
          key == _assignmentIdKey ||
          key.startsWith('${prefix}teacher_v2.class.') ||
          key.startsWith('${prefix}teacher_v2.assignment.')) {
        await prefs.remove(key);
      }
    }
  }

  Future<String?> readClassSelection(String key) async =>
      (await SharedPreferences.getInstance()).getString('$prefix$key');

  Future<void> writeClassSelection(String key, String? classId) async {
    final prefs = await SharedPreferences.getInstance();
    if (classId == null) {
      await prefs.remove('$prefix$key');
    } else {
      await prefs.setString('$prefix$key', classId);
    }
  }
}
