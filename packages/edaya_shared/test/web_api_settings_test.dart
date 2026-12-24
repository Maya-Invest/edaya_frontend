import 'package:edaya_shared/web_api_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'web deployments pin production and ignore stale choices on restart',
    () {
      for (final saved in ['rust', 'local', 'staging', 'https://other.test']) {
        final api = WebApiTargets(inspecting: false, read: () => saved);
        if (WebApiTargets.production) {
          expect(api.origin, 'https://api.edayaplus.com');
          expect(api.targets.values, ['https://api.edayaplus.com']);
        } else if (const bool.fromEnvironment('PIN_WEB_API')) {
          expect(api.origin, WebApiTargets.defaultUrl);
        } else if (const String.fromEnvironment('API_URL').isEmpty) {
          expect(
            api.origin,
            saved == 'staging'
                ? 'https://staging.api.edayaplus.com'
                : 'http://localhost:9999',
          );
        }
      }
    },
  );
  test('inspection ignores preferences and only offers the configured API', () {
    final api = WebApiTargets(inspecting: true, read: () => 'rust');
    expect(api.targets, {'configured': WebApiTargets.defaultUrl});
    expect(api.selected, 'configured');
  });

  test('storage cannot inject a URL or prevent sign-in', () {
    for (final read in [
      () => 'https://unknown.example',
      () => throw StateError('Storage unavailable'),
    ]) {
      final api = WebApiTargets(inspecting: false, read: read);
      expect(api.origin, WebApiTargets.defaultUrl);
      expect(api.selected, 'configured');
    }
  });

  test('only a distinct and enabled preset can override the compiled URL', () {
    final api = WebApiTargets(inspecting: false, read: () => 'rust');
    expect(api.origin, WebApiTargets.defaultUrl);
    expect(
      api.targets.values,
      isNot(contains('https://staging.api-rs.edayaplus.com')),
    );
    final locked =
        WebApiTargets.production || const bool.fromEnvironment('PIN_WEB_API');
    expect(api.targets.values.toSet(), hasLength(api.targets.length));
    if (locked) expect(api.targets, hasLength(1));
    expect(
      WebApiTargets(inspecting: false, read: () => 'staging').origin,
      locked ? WebApiTargets.defaultUrl : WebApiTargets.staging,
    );
  });
}
