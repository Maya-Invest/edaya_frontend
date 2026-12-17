import 'package:edaya_repo/src/android.dart';
import 'package:test/test.dart';

void main() {
  const throttled =
      "Could not GET 'https://repo.maven.apache.org/maven2/org/bouncycastle/bcpkix-jdk15on/1.67/bcpkix-jdk15on-1.67.jar'. Received status code 429 from server: Too Many Requests";
  const retry = 'Retrying Gradle Build: #1, wait time: 100ms';
  final waits = <Duration>[];
  var runs = 0;
  Future<void> build(
    List<String> lines, {
    int? succeedOn,
    bool interrupted = false,
  }) => retryMavenDownloads(
    (onLine) async {
      runs++;
      lines.forEach(onLine);
      return (
        code: runs == succeedOn ? 0 : 1,
        interrupted: interrupted,
        output: '',
      );
    },
    wait: (delay) async {
      waits.add(delay);
    },
  );

  setUp(() {
    runs = 0;
    waits.clear();
  });

  test(
    'rate limits after the immediate Gradle retry back off and recover',
    () async {
      await build([throttled, retry, throttled], succeedOn: 2);
      expect(runs, 2);
      expect(waits.single.inSeconds, inInclusiveRange(60, 75));
    },
  );

  test('persistent rate limits fail after two delayed retries', () async {
    await expectLater(build([throttled]), throwsStateError);
    expect(runs, 3);
    expect(waits.length, 2);
    expect(waits.last.inSeconds, inInclusiveRange(120, 135));
  });

  test('success, cancellation and unrelated failures never wait', () async {
    await build([throttled], succeedOn: 1);
    await expectLater(build([throttled], interrupted: true), throwsStateError);
    for (final lines in [
      ['Compilation failed'],
      [throttled, retry, 'Compilation failed'],
      [throttled.replaceFirst('429', '403')],
      [throttled.replaceFirst('repo.maven.apache.org', 'example.org')],
    ]) {
      await expectLater(build(lines), throwsStateError);
    }
    expect(waits, isEmpty);
  });
}
