# Mobile Levit guidance

Read [the short guide](./LLM-Short.txt) first and [the lifetime and async guide](./LLM.txt) before changing scope boundaries. Use the published 0.2.0 APIs and examples in the [Flutter kit](https://pub.dev/packages/levit_flutter/versions/0.2.0). The mobile workspace guidance and UI specifications still apply.

Run `dart run melos run verify` from the mobile root. This includes a native analyzer plugin check, unit and widget tests. Run the affected isolated integration journeys and both mode-switch tests when changing ownership. Update examples when changing a public interface.

Keep actual instrumentation in debug entry points with synthetic data.
