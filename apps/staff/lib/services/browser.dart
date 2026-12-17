import 'dart:async';
import 'package:edaya_staff/router/staff_navigation.dart';
import 'package:edaya_staff/router/history_address.dart';
import 'dart:js_interop';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

void reload() => web.window.location.reload();
String? read(String key) => web.window.localStorage.getItem(key);
void write(String key, String value) =>
    web.window.localStorage.setItem(key, value);
void language(String code) =>
    web.document.documentElement?.setAttribute('lang', code);

void useStaffUrls(Uri? Function() current, Object? Function() workspace) =>
    setUrlStrategy(_StaffUrls(current, workspace));

bool ownsStaffEntry(Uri from, Uri target) {
  final strategy = urlStrategy;
  return strategy is _StaffUrls && strategy.distance(from, target) != null;
}

bool restoreStaffEntry(Uri from, Uri target) {
  final strategy = urlStrategy;
  return strategy is _StaffUrls && strategy.restore(from, target);
}

class _StaffUrls extends PathUrlStrategy {
  _StaffUrls(this.current, this.workspace)
    : super(BrowserPlatformLocation(), true);
  final Uri? Function() current;
  final Object? Function() workspace;
  final _trail = StaffTrail();
  // A reload starts a new ownership boundary, even on the same URL.
  final _key = 'staff-${DateTime.now().microsecondsSinceEpoch}';
  int? get _entry {
    final state = getState();
    if (state is! Map) return null;
    final value = state[_key];
    return value is num ? value.toInt() : null;
  }

  bool _travelling = false;
  int? distance(Uri from, Uri target) {
    _trail.scope(workspace());
    if (getPath() != from.toString()) return null;
    return _trail.distance(_entry, from, target);
  }

  bool restore(Uri from, Uri target) {
    final count = distance(from, target);
    if (count == null) return false;
    if (!_travelling) {
      _travelling = true;
      unawaited(go(-count).whenComplete(() => _travelling = false));
    }
    return true;
  }

  Object? _tag(Object? state, String url, bool replace) {
    final owner = workspace();
    _trail.scope(owner);
    if (state is! Map || owner == null) return state;
    final uri = Uri.parse(historyAddress(url, current()));
    if (uri.hasFragment ||
        uri.path.startsWith('/invite') ||
        uri.path.startsWith('/account_linking') ||
        uri.path.startsWith('/login')) {
      return state;
    }
    if (!replace && _entry == null) {
      final prior = getState();
      final path = Uri.tryParse(getPath());
      if (prior is Map &&
          path != null &&
          !path.hasFragment &&
          !path.path.startsWith('/invite') &&
          !path.path.startsWith('/account_linking') &&
          !path.path.startsWith('/login')) {
        super.replaceState(
          {...prior, _key: _trail.record(path, replace: true)},
          'flutter',
          path.toString(),
        );
      }
    }
    return {
      ...state,
      _key: _trail.record(uri, replace: replace, current: _entry),
    };
  }

  @override
  void pushState(Object? state, String title, String url) =>
      super.pushState(_tag(state, url, false), title, url);
  @override
  void replaceState(Object? state, String title, String url) =>
      super.replaceState(_tag(state, url, true), title, url);

  @override
  String prepareExternalUrl(String internalUrl) =>
      super.prepareExternalUrl(historyAddress(internalUrl, current()));
}

String? readSession(String key) => web.window.sessionStorage.getItem(key);
void writeSession(String key, String? value) => value == null
    ? web.window.sessionStorage.removeItem(key)
    : web.window.sessionStorage.setItem(key, value);
void remove(String key) => web.window.localStorage.removeItem(key);

void downloadCsv(String filename, String content) {
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  try {
    web.HTMLAnchorElement()
      ..download = filename
      ..href = url
      ..click();
  } finally {
    web.URL.revokeObjectURL(url);
  }
}
