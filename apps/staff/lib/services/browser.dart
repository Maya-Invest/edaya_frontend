import 'package:edaya_staff/router/history_address.dart';
import 'dart:js_interop';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

String? read(String key) => web.window.localStorage.getItem(key);
void write(String key, String value) =>
    web.window.localStorage.setItem(key, value);
void language(String code) =>
    web.document.documentElement?.setAttribute('lang', code);

void useStaffUrls(Uri? Function() current) =>
    setUrlStrategy(_StaffUrls(current));

class _StaffUrls extends PathUrlStrategy {
  _StaffUrls(this.current) : super(BrowserPlatformLocation(), true);
  final Uri? Function() current;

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
