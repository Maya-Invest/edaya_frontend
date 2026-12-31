import 'transport.dart';

/// Stops the reads sent through it once [cancelled] completes, so an answer
/// nobody waits for no longer uses the network. Anything that may change data
/// is sent as usual: stopping it would leave its outcome unknown.
class CancellableTransport implements Transport {
  const CancellableTransport(this._inner, this._cancelled);

  final Transport _inner;
  final Future<void> _cancelled;

  /// Most reads are POST requests, so the method alone does not tell.
  static bool isRead(String method, String path) {
    if (method == 'GET') return true;
    final parts = Uri.parse(path).pathSegments;
    if (method != 'POST' || parts.length < 3 || parts.first != 'core') {
      return false;
    }
    return switch (parts[1]) {
      'queries' => true,
      'entities' => const {'list', 'one', 'count'}.contains(parts.last),
      'platform' => const {'list', 'lookup'}.contains(parts.last),
      _ => false,
    };
  }

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) {
    if (!isRead(method, path)) {
      return _inner.request<T>(method, path, options: options);
    }
    final own = options?.abortTrigger;
    return _inner.request<T>(
      method,
      path,
      options: TransportRequestOptions(
        body: options?.body,
        headers: options?.headers ?? const {},
        abortTrigger: own == null ? _cancelled : Future.any([own, _cancelled]),
      ),
    );
  }
}
