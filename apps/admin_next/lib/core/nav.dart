import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// The current location as reactive state, and the only way to change it.
///
/// Filters, paging and the open record all live in the URL, so every view can
/// be shared, bookmarked and restored.
class Nav extends LevitController {
  late final _location = own(LxVar<Uri>(Uri(path: '/'), isSensitive: true));
  GoRouter? _router;

  Uri get location => _location();

  void attach(GoRouter router) => _router = router;
  void report(Uri uri) => _location.value = uri;

  void open(String path, [Map<String, String?> query = const {}]) => _router?.go(link(path, query));

  static String link(String path, [Map<String, String?> query = const {}]) {
    final kept = {
      for (final e in query.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    return Uri(path: path, queryParameters: kept.isEmpty ? null : kept).toString();
  }

  /// Changes query values in place. Null removes a value.
  void set(Map<String, String?> changes) {
    final now = _location.value;
    open(now.path, {...now.queryParameters, ...changes});
  }
}

/// Query values of one page. Keeps the last ones while another page is open so
/// a page that is leaving never reloads with foreign filters.
class PageQuery {
  PageQuery(this.nav, this.path);

  final Nav nav;
  final String path;
  Map<String, String> _last = const {};

  Map<String, String> read() {
    final uri = nav.location;
    if (uri.path == path) _last = uri.queryParameters;
    return _last;
  }

  static bool same(Map<String, String> a, Map<String, String> b) => mapEquals(a, b);
}

/// Accepts date-only values. Any other deep link value is ignored.
String? utcBound(String? day, {bool end = false}) {
  if (day == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) return null;
  final parsed = DateTime.tryParse('${day}T00:00:00.000Z');
  if (parsed == null || parsed.toIso8601String().substring(0, 10) != day) return null;
  return end ? '${day}T23:59:59.999Z' : '${day}T00:00:00.000Z';
}

String? oneOf(String? value, Iterable<String> allowed) => allowed.contains(value) ? value : null;

/// Accepts only same-origin paths after sign-in.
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
      uri.path.toLowerCase() == '/login') {
    return '/';
  }
  return uri.toString();
}
