import 'dart:js_interop';
import 'package:flutter/material.dart';

@JS('google.accounts.id.initialize')
external void initialize(JSObject config);
@JS('google.accounts.id.renderButton')
external void renderButton(JSObject element, JSObject config);
extension type _Response(JSObject _) implements JSObject {
  external String get credential;
}

// A fresh GIS nonce is required on every attempt. The Flutter plugin's singleton
// initialization only accepts a nonce once for the entire page lifetime.
Future<String?> googleCredential(
  BuildContext context,
  String clientId,
  String? ios,
  String nonce,
) => showDialog<String>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: const Text('Google'),
    content: SizedBox(
      width: 270,
      height: 52,
      child: HtmlElementView.fromTagName(
        tagName: 'div',
        onElementCreated: (element) {
          initialize(
            {
                  'client_id': clientId,
                  'nonce': nonce,
                  'callback': ((_Response r) {
                    if (ctx.mounted && ModalRoute.of(ctx)?.isCurrent == true) {
                      Navigator.pop(ctx, r.credential);
                    }
                  }).toJS,
                }.jsify()!
                as JSObject,
          );
          renderButton(
            element as JSObject,
            {'theme': 'outline', 'size': 'large', 'width': 250}.jsify()!
                as JSObject,
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
      ),
    ],
  ),
);
