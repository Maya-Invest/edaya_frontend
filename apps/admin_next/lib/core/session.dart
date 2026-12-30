import 'dart:convert';
import 'dart:math';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';

typedef Json = PlatformJson;

/// Tasks that touch identity never reach diagnostics.
const privateTask = LevitTaskMeta(sensitive: true);

enum Admission { loading, anonymous, restricted, error, ready }

/// The signed-in platform operator.
class Operator {
  Operator(AdminPlatformMeResponse data)
    : id = data.actorId,
      subjectId = data.subjectId,
      email = data.email,
      permissions = Set.unmodifiable(data.permissions) {
    if (data.kind != 'platform') {
      throw const FormatException('Expected a platform identity');
    }
  }

  /// Records name people in two ways: assignments use the operator [id], while
  /// authorship and the audit trail use the sign-in account, [subjectId].
  final String id, subjectId, email;
  final Set<String> permissions;

  /// `can('SCHOOL_READ')` or `can('S2S_CLIENT_READ')`.
  bool can(String key) => permissions.contains(key.startsWith('S2S_') ? key : 'PLATFORM_$key');
  bool canAny(Iterable<String> keys) => keys.any(can);
}

String newRequestId() {
  final random = Random.secure();
  final b = List.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}'
      '-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Admission to platform administration, and the only way to its API.
class Session extends LevitController with LevitTasksMixin {
  Session(this.auth, {Transport? transport}) {
    _transport = _PlatformOnly(
      transport ??
          HttpTransport(
            baseUrl: auth.baseUrl,
            client: auth.businessHttpClient,
            getAccessToken: auth.getAccessToken,
            invalidateAccessToken: auth.invalidateAccessToken,
          ),
      onDenied: () => restore(quiet: true),
      generation: () => _generation,
    );
    api = PlatformClient(_transport);
  }

  final AuthClient auth;
  late final Transport _transport;
  late final PlatformClient api;

  /// The same API for one task: its reads stop when the task is cancelled.
  PlatformClient cancelledBy(Future<void> cancelled) =>
      PlatformClient(CancellableTransport(_transport, cancelled));

  /// The generated client cannot return the empty answer the server gives for
  /// an email nobody uses.
  Future<Json?> inspectAccount(Json body) => _transport.request<Json?>(
    'POST',
    '/core/platform/accounts/inspect',
    options: TransportRequestOptions(headers: const {'X-Actor-Kind': 'platform'}, body: body),
  );

  late final _admission = own(Admission.loading.lx);
  late final _operator = own(LxVar<Operator?>(null, isSensitive: true));
  int _generation = 0;
  bool _signingOut = false;

  /// Failed attempts at one change keep one request id, so a retry after a
  /// lost response can never apply it twice.
  final _requests = <String, String>{};

  LxReadable<Admission> get admission => _admission.asReadable;
  Operator? get operator => _operator();
  bool can(String key) => _operator()?.can(key) ?? false;
  bool canAny(Iterable<String> keys) => _operator()?.canAny(keys) ?? false;

  /// [quiet] keeps the current page while permissions are read again.
  Future<void> restore({bool quiet = false}) async {
    if (isClosed || _signingOut) return;
    await runJoin<void>('admission', (task) async {
      final ticket = ++_generation;
      bool stale() => ticket != _generation || isClosed || task.isCancelled;
      if (!quiet) {
        _operator.value = null;
        _admission.value = Admission.loading;
      }
      // On the web the browser holds the renewal credential as a cookie.
      if (edayaHttpUsesBrowserCredentials) auth.clearCredentials();
      void settle(Admission next, [Operator? operator]) => Levit.batch(() {
        _operator.value = operator;
        _admission.value = next;
      });
      try {
        final session = await auth.getSession();
        if (stale()) return;
        if (session.error != null) throw session.error!;
        if (session.data == null) return settle(Admission.anonymous);
        final operator = Operator(await api.me());
        if (stale()) return;
        settle(Admission.ready, operator);
      } catch (error) {
        if (stale()) return;
        settle(
          error is ApiError && const [401, 403].contains(error.status)
              ? Admission.restricted
              : Admission.error,
        );
      }
    }, metadata: privateTask);
  }

  Future<bool> signOut() => runJoin<bool>('sign-out', (_) async {
    _signingOut = true;
    _generation++;
    _operator.value = null;
    _admission.value = Admission.loading;
    try {
      return (await auth.signOut()).isSuccess;
    } catch (_) {
      return false;
    } finally {
      auth.clearCredentials();
      _requests.clear();
      _signingOut = false;
      if (!isClosed) _admission.value = Admission.anonymous;
    }
  }, metadata: privateTask);

  /// Sends one change with a request id that stays stable across retries of
  /// the same intent.
  Future<T> change<T>(String action, Json body, Future<T> Function(Json) send) async {
    final intent = jsonEncode([_operator.value?.id, action, body]);
    final id = _requests.putIfAbsent(intent, newRequestId);
    final result = await send({...body, 'requestId': id});
    _requests.remove(intent);
    return result;
  }

  @override
  Future<void> onClose() async {
    _generation++;
    auth.clearCredentials();
    auth.httpClient.close();
    if (edayaHttpUsesBrowserCredentials) auth.businessHttpClient.close();
    await super.onClose();
  }
}

/// Refuses anything but platform endpoints, and re-reads permissions when the
/// server stops accepting them.
class _PlatformOnly implements Transport {
  _PlatformOnly(this.inner, {required this.onDenied, required this.generation});

  final Transport inner;
  final Future<void> Function() onDenied;
  final int Function() generation;

  @override
  Future<T> request<T>(String method, String path, {TransportRequestOptions? options}) async {
    final allowed =
        path.startsWith('/core/platform/') ||
        path == '/core/platform-users' ||
        path.startsWith('/core/platform-users/') ||
        (method == 'GET' && path == '/core/authorization/permission-catalog');
    if (!allowed) throw ArgumentError('Platform endpoint required');
    final ticket = generation();
    try {
      return await inner.request<T>(method, path, options: options);
    } on ApiError catch (error) {
      if (ticket == generation() &&
          path != '/core/platform/me' &&
          const [401, 403].contains(error.status)) {
        await onDenied();
      }
      rethrow;
    }
  }
}
