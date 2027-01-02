import 'dart:convert';
import 'dart:io';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/core/clock.dart' as app;
import 'package:edaya_staff/core/json.dart';
import 'package:edaya_staff/core/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The demo school's answers to every page, recorded from a local API by
/// `test/live/record_test.dart`. Everybody in it is invented.
File tapeOf(String who) => File('test/recorded/$who.json.gz');

/// Two requests are the same when they ask the same thing, whatever the order
/// of their fields.
String question(String method, Uri url, String body) {
  // Both languages read the same records.
  final query = [
    for (final e in url.queryParameters.entries)
      if (e.key != 'lang') '${e.key}=${e.value}',
  ]..sort();
  return '$method ${url.path}?${query.join('&')} ${body.isEmpty ? '' : jsonEncode(_sorted(jsonDecode(body)))}';
}

Object? _sorted(Object? value) => switch (value) {
  final Map<dynamic, dynamic> map => {
    for (final key in map.keys.map((k) => '$k').toList()..sort()) key: _sorted(map[key]),
  },
  final List<dynamic> list => [for (final item in list) _sorted(item)],
  _ => value,
};

/// A few questions live among the commands.
bool _asks(Uri url) => url.pathSegments.last.startsWith('get-');

bool _reads(String method, Uri url) =>
    url.path.startsWith('/core/') &&
    !url.path.startsWith('/core/files/') &&
    (!url.path.startsWith('/core/commands/') || _asks(url)) &&
    (method == 'GET' || method == 'POST');

/// Passes requests on and keeps the answers to reads. Sign-in is never kept.
class Recorder extends http.BaseClient {
  Recorder() : _inner = http.Client();
  final http.Client _inner;
  final answers = <String, List<Object?>>{};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = request is http.Request ? request.body : '';
    final response = await http.Response.fromStream(await _inner.send(request));
    // A page read twice may answer “unchanged”, without its content.
    if (response.statusCode != 304 &&
        _reads(request.method, request.url) &&
        !response.body.contains('downloadUrl') &&
        !request.url.path.contains('login-code')) {
      answers[question(request.method, request.url, body)] = [
        response.statusCode,
        response.body.isEmpty ? null : jsonDecode(response.body),
      ];
    }
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
      reasonPhrase: response.reasonPhrase,
    );
  }

  void save(String who, {required DateTime at, required AuthUser user}) =>
      tapeOf(who).writeAsBytesSync(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'at': at.toUtc().toIso8601String(),
              'user': {'id': user.id, 'name': user.name, 'email': user.email},
              'answers': answers,
            }),
          ),
        ),
      );
}

typedef Sent = ({String command, Json body});

/// Plays a recording back. Changes are answered by [onCommand] and kept in
/// [sent].
class Tape {
  Tape(String who, {this.onCommand, this.alter})
    : _data = jsonDecode(utf8.decode(gzip.decode(tapeOf(who).readAsBytesSync()))) as Json {
    app.clock = () => at;
    addTearDown(() => app.clock = DateTime.now);
  }

  final Json _data;
  Future<http.Response> Function(Sent sent)? onCommand;
  final sent = <Sent>[];

  /// Changes what a read answers, or answers one that was not recorded.
  /// [answer] is null for those.
  Object? Function(String path, Object? body, Object? answer)? alter;

  /// Keeps the first answer waiting, as a slow connection does.
  Future<void>? hold;

  /// Filters applied to the demo school's directory reads.
  final directoryReads = <Uri>[];

  /// What a page asked that was not recorded.
  final unknown = <String>{};
  DateTime get at => DateTime.parse(_data.s('at'));

  Session session() =>
      Session(AuthClient(baseUrl: 'http://127.0.0.1:1', client: MockClient(_answer)));

  static http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> _answer(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/edaya/session')) {
      await hold;
      final user = _data.obj('user');
      return json({
        'user': {...user, 'emailVerified': true},
        'session': {
          'id': 'recorded',
          'userId': user['id'],
          'expiresAt': at.add(const Duration(days: 7)).toIso8601String(),
        },
      });
    }
    if (!path.startsWith('/core/')) {
      return json({
        'accessToken': 'recorded.test.token',
        'tokenType': 'Bearer',
        'expiresAt': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
      });
    }
    if (path.endsWith('/quick-login-code')) return json({'code': 'forbidden'}, 403);
    if (path.startsWith('/core/commands/') && !_asks(request.url)) {
      final change = (
        command: path.split('/').last,
        body: request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Json,
      );
      sent.add(change);
      return await onCommand?.call(change) ?? json(change.body);
    }
    // Photos are asked for in groups that depend on what is on screen.
    if (path.endsWith('get-student-portrait-grants')) return json({'grants': const []});
    if (path.startsWith('/core/directory/')) directoryReads.add(request.url);
    final asked = question(request.method, request.url, request.body);
    final answer = (_data.obj('answers')[asked]) as List?;
    final changed = alter?.call(
      path,
      request.body.isEmpty ? null : jsonDecode(request.body),
      answer?[1],
    );
    if (changed != null) return json(changed);
    if (answer == null) {
      unknown.add(asked);
      return json({'code': 'NOT_RECORDED'}, 404);
    }
    return json(answer[1], answer[0] as int);
  }
}
