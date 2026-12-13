// Use the apps' own Dart transport, generated methods and conditional cache.
import 'dart:convert';
import 'dart:io';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:http/http.dart' as http;

Future<void> main(List<String> arguments) async {
  final base = Platform.environment['EDAYA_API_URL']!;
  if (Uri.parse(base).host != '127.0.0.1') {
    throw StateError('Local Worker required');
  }
  final rounds = int.parse(Platform.environment['MOBILE_SAMPLES'] ?? '40');
  if (rounds < 1 || rounds > 1000) {
    throw ArgumentError('Expected 1 to 1000 MOBILE_SAMPLES');
  }
  Future<dynamic> auth(
    String action,
    Map<String, Object?> body, [
    String? renewal,
  ]) async {
    final r = await http.post(
      Uri.parse('$base/auth/edaya/$action'),
      headers: {
        'content-type': 'application/json',
        'x-edaya-client': 'native',
        if (renewal != null) 'authorization': 'Bearer $renewal',
      },
      body: jsonEncode(body),
    );
    if (r.statusCode != 200) {
      throw StateError('$action HTTP ${r.statusCode}');
    }
    return jsonDecode(r.body);
  }

  Future<Map<String, String>> credentials(
    String kind,
    String id,
    String value,
  ) async {
    final challenge = (await auth('otp/start', {
      'kind': 'email',
      'value': value,
    }))['challenge'];
    final code = (await auth('testing/otp', {'challenge': challenge}))['otp'];
    final token = (await auth('otp/verify', {
      'challenge': challenge,
      'code': code,
    }))['token'];
    final access = (await auth('access-token', {
      'resource': base,
    }, token))['accessToken'];
    return {
      'kind': kind,
      'actorId': id,
      'base': base,
      'schoolId': 'sch-edaya-ci-cocody',
      'year': '2025-ci',
      'accessToken': access,
    };
  }

  final pool = http.Client();
  SchoolClient client(dynamic profile) => SchoolClient(
    HttpTransport(
      baseUrl: profile['base'],
      client: pool,
      getAccessToken: ({required Uri resource}) async => profile['accessToken'],
      getActorKind: () => profile['kind'],
      getActorId: () => profile['actorId'],
      getSchoolId: () => profile['schoolId'],
      getAcademicYearId: () => profile['year'],
    ),
  );
  final clients = {
    'teacher': client(
      await credentials('teacher', 'ci-t1', 'a.toure@ecole-ci.edaya.dev'),
    ),
    'guardian': client(
      await credentials('guardian', 'ci-g1', 'm.kone@mail.ci'),
    ),
  };
  const term = {'academicYearId': '2025-ci'};
  const group = {...term, 'classGroupId': 'ci-6a'};
  const dates = {'startDate': '2026-09-14', 'endDate': '2026-09-19'};
  const child = {...group, 'studentId': 'ci-s1', 'day': '2026-09-17'};
  final samples = <Map<String, dynamic>>[];
  try {
    for (var i = -2; i < rounds; i++) {
      for (final role in ['teacher', 'guardian']) {
        final api = clients[role]!;
        final clock = Stopwatch()..start();
        String status = 'ok';
        try {
          if (role == 'teacher') {
            final catalog = await api.getTeacherAssignmentCatalog(term);
            final students = await api.getTeacherClassRoster(group);
            final timetable = await api.getTeacherTimetable({
              'startDate': '2026-09-14',
              'endDate': '2026-09-15',
              'teacherId': 'ci-t1',
            });
            if (catalog['assignments'].length != 8 ||
                students['students'].length != 6 ||
                timetable['events'].length != 2) {
              status = 'content';
            }
          } else {
            final choices = await api.getGuardianChildChoices({});
            final home = await api.getGuardianHome(child);
            final timetable = await api.getStudentTimetable({
              ...dates,
              'studentId': 'ci-s1',
            });
            if (choices['children'].length != 2 ||
                home['events'].length != 2 ||
                timetable['events'].length != 5) {
              status = 'content';
            }
          }
        } on ApiError catch (e) {
          status = e.status.toString();
        } catch (e) {
          status = e.runtimeType.toString();
        }
        clock.stop();
        if (i >= 0) {
          samples.add({
            'name': role,
            'round': i,
            'status': status,
            'ms': clock.elapsedMicroseconds / 1000,
          });
        }
      }
    }
    Directory('.ci-evidence').createSync(recursive: true);
    File(
      '.ci-evidence/rust-mobile.json',
    ).writeAsStringSync(jsonEncode(samples));
    if (samples.any((v) => v['status'] != 'ok')) {
      throw StateError('Mobile benchmark checks failed');
    }
    stdout.writeln('Completed $rounds rounds of Teacher and Guardian journeys');
  } finally {
    pool.close();
  }
}
