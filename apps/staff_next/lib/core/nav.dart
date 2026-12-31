import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Router;
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// The current address as reactive state, and the only way to change it.
///
/// Filters, tabs, the open record and what is peeked at all live in the
/// address, so every view can be shared, bookmarked and restored.
class Nav extends LevitController {
  late final _location = own(LxVar<Uri>(Uri(path: '/'), isSensitive: true));
  GoRouter? _router;

  /// The addresses people jumped from, the latest last.
  late final _trail = own(LxVar<List<Uri>>(const [], isSensitive: true));

  /// Tells which page an address belongs to. Null is outside the workspace.
  String? Function(Uri uri) pageOf = (uri) => uri.path;
  String? _visit;
  bool _jump = false, _passing = false;

  Uri get location => _location();
  Uri get now => _location.value;

  void attach(GoRouter router) => _router = router;

  /// Follows the address. Landing on another page remembers the way back,
  /// with the filters and the record that were open there.
  void report(Uri uri) {
    final before = _location.value;
    if (before == uri) return;
    if (_passing) {
      _passing = false;
      _location.value = uri;
      return;
    }
    final chosen = _visit != null && Uri.parse(_visit!).path == uri.path;
    final jumped = _jump;
    _visit = null;
    _jump = false;
    final from = pageOf(before), to = pageOf(uri);
    final trail = _trail.value;
    final next = chosen || to == null
        ? const <Uri>[]
        : trail.isNotEmpty && trail.last == _settled(uri)
        ? trail.sublist(0, trail.length - 1)
        : from != null && (from != to || jumped && before.path != uri.path)
        ? [...trail.skip(trail.length > 11 ? 1 : 0), _settled(before)]
        : trail;
    Levit.batch(() {
      if (!identical(next, trail)) _trail.value = next;
      _location.value = uri;
    });
  }

  List<Uri> get trail => _trail();

  /// Returns to where the last jump started.
  void back() {
    if (_trail.value.lastOrNull case final from?) go('$from');
  }

  /// Another school or year has its own pages to return to.
  void forget() => _trail.value = const [];

  /// Opens a page chosen in the navigation, where there is nothing to return to.
  void visit(String path) {
    _visit = path;
    open(path);
  }

  /// Opens a record from another one, even when both are on the same page.
  void jump(String path) {
    _jump = true;
    open(path);
  }

  /// Moves on from an address that only leads to another. It leaves no trace,
  /// here or in the browser's history.
  void pass(BuildContext context, String path) {
    _passing = true;
    Router.neglect(context, () => open(path));
  }

  /// An address without what was only open over its page.
  static Uri _settled(Uri uri) {
    final kept = {...uri.queryParameters}
      ..remove('peek')
      ..remove('do')
      ..remove('on');
    return Uri(path: uri.path, queryParameters: kept.isEmpty ? null : kept);
  }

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
