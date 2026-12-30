import 'dart:js_interop';

import 'package:web/web.dart' as web;

String? readPreference(String key) => web.window.localStorage.getItem(key);

void writePreference(String key, String? value) => value == null
    ? web.window.localStorage.removeItem(key)
    : web.window.localStorage.setItem(key, value);

void setDocumentLanguage(String code) => web.document.documentElement?.setAttribute('lang', code);

void setDocumentTitle(String title) => web.document.title = title;

void reload() => web.window.location.reload();

/// Lets the browser ask before a tab with unsaved work closes.
void guardUnload(bool Function() dirty) {
  web.window.addEventListener(
    'beforeunload',
    ((web.Event event) {
      if (dirty()) event.preventDefault();
    }).toJS,
  );
}
