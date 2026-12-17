import 'dart:js_interop';
import 'package:intl/intl.dart';
import 'package:web/web.dart' as web;

String? readPreference(String key) => web.window.localStorage.getItem(key);
void writePreference(String key, String? value) {
  if (value == null) {
    web.window.localStorage.removeItem(key);
  } else {
    web.window.localStorage.setItem(key, value);
  }
}

void reload() => web.window.location.reload();
void language(String lang) {
  // The picker uses Intl's default locale for spoken day names.
  Intl.defaultLocale = lang;
  web.document.documentElement?.setAttribute('lang', lang);
}

bool confirmDiscard(String message) => web.window.confirm(message);
void Function() listenForEscape(void Function() dismiss) {
  final listener = ((web.KeyboardEvent event) {
    if (event.key == 'Escape' &&
        !event.isComposing &&
        web.document.activeElement == web.document.body) {
      event.stopImmediatePropagation();
      event.preventDefault();
      dismiss();
    }
  }).toJS;
  web.window.addEventListener('keydown', listener, true.toJS);
  return () => web.window.removeEventListener('keydown', listener, true.toJS);
}
