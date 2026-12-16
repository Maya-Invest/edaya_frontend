import 'dart:convert';
import 'dart:math';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'stub.dart' if (dart.library.js_interop) 'browser.dart' as browser;

const privateTask = LevitTaskMetadata(sensitive: true);
typedef Json = PlatformJson;
const production = bool.fromEnvironment(
  'PRODUCTION',
  defaultValue: kReleaseMode,
);
const development = kDebugMode && !production;
const staging = 'https://staging.api-rs.edayaplus.com';
const configured = String.fromEnvironment(
  'API_URL',
  defaultValue: production
      ? 'https://api-rs.edayaplus.com'
      : development
      ? 'http://localhost:9999'
      : staging,
);
const presets = {
  'rust': staging,
  'staging': 'https://staging.api.edayaplus.com',
  if (development) 'local': 'http://localhost:9999',
};
final defaultUrl = configured.replaceFirst(RegExp(r'/+$'), '');
final targets = {
  'configured': defaultUrl,
  if (!const bool.fromEnvironment('PIN_WEB_API'))
    for (final entry in presets.entries)
      if (entry.value != defaultUrl) entry.key: entry.value,
};
const targetKey = 'edaya:api-target';
String preference(String key, Iterable<String> options, String fallback) {
  try {
    final value = browser.readPreference(key);
    if (value != null && options.contains(value)) return value;
  } catch (_) {}
  return fallback;
}

const inspecting = bool.fromEnvironment('ADMIN_INSPECT');
String get target => production || inspecting
    ? 'configured'
    : preference(targetKey, targets.keys, 'configured');
String safeReturn(String? raw) {
  if (raw == null ||
      !raw.startsWith('/') ||
      raw.contains('\\') ||
      RegExp(r'[\x00-\x1f]').hasMatch(raw)) {
    return '/';
  }
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.hasAuthority ||
      uri.hasScheme ||
      uri.path.startsWith('//') ||
      RegExp(r'%(2f|5c|0a|0d)', caseSensitive: false).hasMatch(uri.path) ||
      uri.path.toLowerCase() == '/login') {
    return '/';
  }
  return uri.toString();
}

String uuid() {
  final random = Random.secure();
  final b = List.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  return [
    for (int i = 0; i < 16; i++)
      '${[4, 6, 8, 10].contains(i) ? '-' : ''}${b[i].toRadixString(16).padLeft(2, '0')}',
  ].join();
}

class Operator {
  Operator.fromJson(Json data)
    : this.fromResponse(AdminPlatformMeResponse(data));
  Operator.fromResponse(AdminPlatformMeResponse data)
    : id = data.actorId,
      email = data.email,
      permissions = Set.unmodifiable(data.permissions) {
    if (data.kind != 'platform') {
      throw const FormatException('Expected platform identity');
    }
  }
  final String id, email;
  final Set<String> permissions;
  bool can(String key) =>
      permissions.contains(key.startsWith('S2S_') ? key : 'PLATFORM_$key');
}

class PageResult {
  PageResult.fromResponse(AdminLookupSchoolsResponse data)
    : rows = data.items,
      total = data.total.toInt();
  final List<Json> rows;
  final int? total;
}

class Mutation {
  String? _fingerprint;
  String? _request;
  bool busy = false;
  Future<Json?> run(
    Operator actor,
    String action,
    Json body,
    Future<Json> Function(Json) send,
    bool Function() current,
  ) async {
    if (busy || !current()) return null;
    final key = jsonEncode([actor.id, action, body]);
    if (key != _fingerprint) {
      _fingerprint = key;
      _request = uuid();
    }
    busy = true;
    try {
      final result = await send({...body, 'requestId': _request});
      _fingerprint = null;
      return current() ? result : null;
    } finally {
      busy = false;
    }
  }
}

enum Admission { loading, anonymous, restricted, ready, error }

// Constructed inside the session factory so Levit links these sources to
// the same application lifetime, including in isolated test scopes.
class AdminPreferences {
  final _locale = LxVar(preference('edaya-admin-locale', ['fr', 'en'], 'fr'));
  final _mode = LxVar(
    preference('edaya-admin-theme', ['system', 'light', 'dark'], 'system'),
  );
  final _palette = LxVar(
    preference('edaya-admin-palette', ['edaya', 'default'], 'edaya'),
  );
  String get locale => _locale.value;
  String get mode => _mode.value;
  String get palette => _palette.value;
  String t(String en, String fr) => locale == 'en' ? en : fr;
  void select(String key, String value) {
    switch (key) {
      case 'locale':
        _locale.value = value;
        browser.language(value);
      case 'theme':
        _mode.value = value;
      case 'palette':
        _palette.value = value;
    }
    try {
      browser.writePreference('edaya-admin-$key', value);
    } catch (_) {}
  }
}

class AdminSession extends LevitController with LevitTasksMixin {
  AdminSession(this.auth, {Transport? transport}) {
    client = PlatformClient(
      _Guard(
        transport ??
            HttpTransport(
              baseUrl: auth.baseUrl,
              client: auth.businessHttpClient,
              getAccessToken: auth.getAccessToken,
              invalidateAccessToken: auth.invalidateAccessToken,
            ),
        restore,
        () => generation,
      ),
    );
  }
  final AuthClient auth;
  late final PlatformClient client;
  final _state = LxVar(Admission.loading);
  Admission get status => _state.value;
  final _actor = LxVar<Operator?>(null, isSensitive: true);
  Operator? get actor => _actor.value;
  final preferences = AdminPreferences();
  String get locale => preferences.locale;
  String get mode => preferences.mode;
  String get palette => preferences.palette;
  String t(String en, String fr) => preferences.t(en, fr);
  void select(String key, String value) => preferences.select(key, value);
  LxReadable<Admission> get admission => _state.asReadable;
  LxReadable<Operator?> get operator => _actor.asReadable;
  bool Function()? allowNavigation;
  int generation = 0;
  bool _signingOut = false;
  Future<void> restore() async {
    if (isClosed || _signingOut) return;
    await runJoin<void>('admission', (task) async {
      final ticket = ++generation;
      _actor.value = null;
      _state.value = Admission.loading;
      // The browser restores its HttpOnly cookie. On the VM, getSession needs
      // the renewal credential returned by the real sign-in flow.
      if (edayaHttpUsesBrowserCredentials) auth.clearCredentials();
      try {
        final session = await auth.getSession();
        if (ticket != generation || isClosed || task.isCancelled) return;
        if (session.error != null) throw session.error!;
        if (session.data == null) {
          _state.value = Admission.anonymous;
          return;
        }
        final user = Operator.fromResponse(await client.me());
        if (ticket != generation || isClosed || task.isCancelled) return;
        _actor.value = user;
        _state.value = Admission.ready;
      } catch (e) {
        if (ticket == generation && !isClosed && !task.isCancelled) {
          _state.value = e is ApiError && [401, 403].contains(e.status)
              ? Admission.restricted
              : Admission.error;
        }
      }
    }, metadata: privateTask);
  }

  Future<bool> logout() => runJoin<bool>('logout', (task) async {
    _signingOut = true;
    generation++;
    _actor.value = null;
    _state.value = Admission.loading;
    try {
      return (await auth.signOut()).isSuccess;
    } catch (_) {
      return false;
    } finally {
      auth.clearCredentials();
      _signingOut = false;
      if (!isClosed) _state.value = Admission.anonymous;
    }
  }, metadata: privateTask);

  @override
  Future<void> onClose() async {
    generation++;
    auth.clearCredentials();
    auth.httpClient.close();
    if (edayaHttpUsesBrowserCredentials) auth.businessHttpClient.close();
    await super.onClose();
  }
}

class _Guard implements Transport {
  _Guard(this.transport, this.denied, this.generation);
  final int Function() generation;
  final Transport transport;
  final Future<void> Function() denied;
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (!(path.startsWith('/core/platform/') ||
        path == '/core/platform-users' ||
        path.startsWith('/core/platform-users/') ||
        method == 'GET' && path == '/core/authorization/permission-catalog')) {
      throw ArgumentError('Platform endpoint required');
    }
    final ticket = generation();
    try {
      return await transport.request<T>(method, path, options: options);
    } on ApiError catch (e) {
      if (ticket == generation() &&
          path != '/core/platform/me' &&
          [401, 403].contains(e.status)) {
        await denied();
      }
      rethrow;
    }
  }
}
