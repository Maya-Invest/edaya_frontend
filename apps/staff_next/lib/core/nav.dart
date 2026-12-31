import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// The current address as reactive state, and the only way to change it.
///
/// Filters, tabs, the open record and what is peeked at all live in the
/// address, so every view can be shared, bookmarked and restored.
class Nav extends LevitController {
  late final _location = own(LxVar<Uri>(Uri(path: '/'), isSensitive: true));
  GoRouter? _router;

  Uri get location => _location();
  Uri get now => _location.value;

  void attach(GoRouter router) => _router = router;
  void report(Uri uri) => _location.value = uri;

  void open(String path, [Map<String, String?> query = const {}]) => go(link(path, query));
  void go(String address) => _router?.go(address);

  static String link(String path, [Map<String, String?> query = const {}]) {
    final kept = {
      for (final e in query.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    return Uri(path: path, queryParameters: kept.isEmpty ? null : kept).toString();
  }

  /// Changes query values in place. Null removes a value.
  void set(Map<String, String?> changes) => open(now.path, {...now.queryParameters, ...changes});

  /// Opens a linked record over the page without leaving it.
  void peek(String kind, String id) => set({'peek': '$kind:$id'});
  void endPeek() => set({'peek': null});
}

/// Whether going from [a] to [b] only opens or closes a peek. The page under
/// it stays as it is, with whatever is being typed there.
bool onlyPeeks(Uri a, Uri b) =>
    a.path == b.path &&
    mapEquals({...a.queryParameters}..remove('peek'), {...b.queryParameters}..remove('peek'));

String? oneOf(String? value, Iterable<String> allowed) => allowed.contains(value) ? value : null;

/// Accepts only addresses inside the app after sign-in.
String safeReturn(String? raw) {
  if (raw == null ||
      !raw.startsWith('/') ||
      raw.contains(r'\') ||
      RegExp(r'[\x00-\x1f]').hasMatch(raw)) {
    return '/';
  }
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.hasAuthority ||
      uri.hasScheme ||
      uri.path.startsWith('//') ||
      RegExp(r'%(2f|5c|0a|0d)', caseSensitive: false).hasMatch(uri.path) ||
      uri.path.toLowerCase().startsWith('/login')) {
    return '/';
  }
  return uri.toString();
}
