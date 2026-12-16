import 'dart:convert';
import 'package:test/test.dart';
import 'package:edaya_repo/src/integration.dart';
import 'package:edaya_repo/src/runtime.dart';
import 'package:edaya_repo/src/android.dart';
import 'package:edaya_repo/src/smoke.dart';

void main() {
  test('missing or debug Android signing is rejected before packaging', () {
    expect(() => signingProperties(''), throwsStateError);
    expect(
      () => signingProperties(
        'keyAlias=androiddebugkey\nkeyPassword=secret\nstorePassword=secret\nstoreFile=test.jks',
      ),
      throwsStateError,
    );
    expect(
      signingProperties(
        'keyAlias=release\nkeyPassword=key-secret\nstorePassword=store-secret\nstoreFile=test.jks',
      )['keyAlias'],
      'release',
    );
  });
  test('diagnostics redact injected credentials and database URLs', () {
    final text = redact(
      'unique-secret-value postgres://name:password@db/test Basic encoded',
      environment: {'KEY_PASSWORD': 'unique-secret-value'},
    );
    expect(text, isNot(contains('unique-secret-value')));
    expect(text, isNot(contains('name:password')));
    expect(text, isNot(contains('encoded')));
  });
  List<String> events({String result = 'success', bool skipped = false}) => [
    jsonEncode({
      'type': 'testStart',
      'test': {'id': 1, 'name': '[teacher.roster.read] roster', 'line': 42},
    }),
    jsonEncode({
      'type': 'testDone',
      'testID': 1,
      'result': result,
      'skipped': skipped,
    }),
    jsonEncode({'type': 'done', 'success': true}),
  ];
  const required = ['teacher.roster.read'];
  test('scenario times use matched runner events and remain optional', () {
    final timed = events();
    timed[0] = jsonEncode({...jsonDecode(timed[0]) as Map, 'time': 180});
    timed[1] = jsonEncode({...jsonDecode(timed[1]) as Map, 'time': 253});
    final report = evaluate(timed, 0, required);
    expect(report['tests'].single['durationMs'], 73);
    expect(
      evaluate(events(), 0, required)['tests'].single['durationMs'],
      isNull,
    );
  });
  test('failure diagnostics identify scenarios without exposing test data', () {
    final report = evaluate(
      [
        ...events(result: 'failure'),
        jsonEncode({'type': 'error', 'error': 'private account data'}),
      ],
      1,
      required,
    );
    expect(scenarioFailures(report, [...required, 'not.run']), {
      'teacher.roster.read': 'failed',
      'not.run': 'missing',
    });
    expect(
      scenarioFailures(evaluate(events(), 0, required), required),
      isEmpty,
    );
    expect(
      scenarioFailures(evaluate(events(skipped: true), 0, required), required),
      {'teacher.roster.read': 'skipped'},
    );
  });
  test(
    'accepts complete real execution',
    () => expect(evaluate(events(), 0, required)['ok'], isTrue),
  );
  test(
    'rejects failure despite zero exit',
    () =>
        expect(evaluate(events(result: 'failure'), 0, required)['ok'], isFalse),
  );
  test(
    'rejects skipped test',
    () => expect(evaluate(events(skipped: true), 0, required)['ok'], isFalse),
  );
  test(
    'rejects zero tests',
    () => expect(
      evaluate(['{"type":"done","success":true}'], 0, required)['ok'],
      isFalse,
    ),
  );
  test(
    'rejects missing required scenario',
    () => expect(evaluate(events(), 0, ['another.scenario'])['ok'], isFalse),
  );
  test(
    'rejects incomplete run',
    () => expect(evaluate(events().take(2), 0, required)['ok'], isFalse),
  );
  test('rejects nonzero child exit even with successful events', () {
    expect(evaluate(events(), 1, required)['ok'], isFalse);
  });
  test('rejects a started scenario without a terminal result', () {
    final report = evaluate([events().first, events().last], 0, required);
    expect(report['ok'], isFalse);
    expect((report['tests'] as List).single['status'], 'blocked');
  });
  test('rejects unregistered executed scenarios', () {
    expect(evaluate(events(), 0, [])['ok'], isFalse);
  });
  test(
    'widget evidence permits ordinary unit tests and requires every owned case',
    () {
      final mixed = [
        ...events().take(2),
        jsonEncode({
          'type': 'testStart',
          'test': {'id': 2, 'name': 'ordinary widget', 'line': 17},
        }),
        jsonEncode({
          'type': 'testDone',
          'testID': 2,
          'result': 'success',
          'skipped': false,
        }),
        events().last,
      ];
      expect(evaluate(mixed, 0, required, onlyRegistered: true)['ok'], isTrue);
      expect(
        evaluate(mixed, 0, ['missing.widget'], onlyRegistered: true)['ok'],
        isFalse,
      );
      expect(
        evaluate(
          events(skipped: true),
          0,
          required,
          onlyRegistered: true,
        )['ok'],
        isFalse,
      );
    },
  );
  test(
    'rejects runner errors',
    () => expect(
      evaluate(
        [...events(), '{"type":"error","error":"fixture failed"}'],
        0,
        required,
      )['ok'],
      isFalse,
    ),
  );
  test(
    'rejects duplicate scenario IDs',
    () => expect(
      evaluate(
        [
          ...events(),
          jsonEncode({
            'type': 'testStart',
            'test': {
              'id': 2,
              'name': '[teacher.roster.read] duplicate',
              'line': 10,
            },
          }),
        ],
        0,
        required,
      )['ok'],
      isFalse,
    ),
  );
  final contract = {
    'features': [
      {
        'id': 'teacher.classes',
        'routes': ['/classes'],
        'actions': [
          {'id': 'teacher.classes.read', 'scenarios': required},
        ],
      },
    ],
  };
  test('requires exact route coverage', () {
    expect(featureProblems(contract, required, ['/classes']), isEmpty);
    expect(
      featureProblems(contract, required, ['/classes', '/new']),
      isNotEmpty,
    );
    expect(featureProblems(contract, [], ['/classes']), isNotEmpty);
    expect(featureProblems(contract, required, null), isNotEmpty);
    expect(featureProblems(contract, required, []), isNotEmpty);
  });
  test('redacts credentials while retaining route placeholders', () {
    final safe = redact(
      '/invite/:token /invite/private-token Bearer abc otp=123456',
    );
    expect(safe, contains('/invite/:token'));
    expect(safe, isNot(contains('private-token')));
    expect(safe, isNot(contains('abc')));
    expect(safe, isNot(contains('123456')));
  });
  test('destination controls backend selection', () {
    expect(backendBranch('production'), 'main');
    expect(backendBranch('staging'), 'staging');
    expect(() => backendBranch('feature'), throwsArgumentError);
  });
  test('rejects unsigned, debug and wrong-application APKs', () {
    expect(
      () => verifyApkIdentity(
        'abc',
        'certificate SHA-256 digest: abc',
        'app.id',
        "package: name='app.id'",
      ),
      returnsNormally,
    );
    for (final signature in [
      '',
      'certificate SHA-256 digest: wrong',
      'certificate SHA-256 digest: abc Android Debug',
    ]) {
      expect(
        () => verifyApkIdentity(
          'abc',
          signature,
          'app.id',
          "package: name='app.id'",
        ),
        throwsStateError,
      );
    }
    expect(
      () => verifyApkIdentity(
        'abc',
        'certificate SHA-256 digest: abc',
        'app.id',
        "package: name='other'",
      ),
      throwsStateError,
    );
  });
  test(
    'staging smoke rejects test overrides and missing private sessions',
    () => expect(
      smokePreflight({
        'EDAYA_API_URL': 'http://localhost',
        'TEST_OTP_ACCESS': 'true',
      }),
      hasLength(3),
    ),
  );
}
