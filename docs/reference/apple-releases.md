# Apple releases

Both stores now publish the v2 workspaces. Android keeps its existing package IDs and upload keys. Apple uses these existing v2 registrations:

| App key | Workspace | iOS bundle ID | Apple team |
| --- | --- | --- | --- |
| `guardian` | `apps/guardian` | `ca.maya-invest.edaya.guardian` | `SQFU4GGCX2` |
| `teacher` | `apps/teacher` | `ca.maya-invest.edaya.teacher` | `SQFU4GGCX2` |

`tooling/apple/apps.json` is the Apple release configuration. Each app key maps to its workspace and selects its signing profile. iOS bundle IDs intentionally differ from Android IDs.

## Pipeline

A merge into `staging` uploads to TestFlight. Production needs a fresh [approved manual Deploy dispatch](ci-setup.md#deployment-prerequisites) for the selected app. Review TestFlight upload and production App Review submission as separate effects. Both apps use Swift Package Manager for native Flutter plugins. Each Apple build restores the verified client, source and Dart lockfile, and runs on macOS 15 with Flutter 3.44.8, Xcode 26.1.1, Ruby 3.3 and the locked Fastlane dependencies. The IPA check verifies the bundle ID, signing certificate, team, build number and distribution push entitlement.

| Branch | Compiled API | Delivery |
| --- | --- | --- |
| `staging` | `https://staging.api.edayaplus.com` | Upload changed signed IPAs to TestFlight and wait for processing |
| `main` | `https://api.edayaplus.com` | Upload fresh production IPAs, wait for processing and submit those exact builds for App Review |

Create an internal TestFlight group with automatic distribution for each app and add testers. Complete any encryption/export compliance prompts in App Store Connect. On staging, verify both apps are installable by that group. On production, the job reads each version and build number from its own upload evidence, verifies the source commit and app identity, and checks that Apple has processed that application’s build before submitting it. After approval, release manually in App Store Connect.

The Apple job uses a temporary signing keychain and removes restored signing material after the build. GitHub artifacts include signed IPAs and per-app evidence.

## Credentials

GitHub has `IOS_SIGNING_BUNDLE` and `APP_STORE_CONNECT_API_KEY_JSON` as repository Actions secrets. Both branches use them. The distribution bundle contains the certificate, private key, password and an App Store profile for each app. The team key must cover both app records and have App Manager access for production submission. When using separate environment secrets, a Developer key suffices in `staging` and an App Manager key is required in `production`.

API key JSON (the `key` field is the full `.p8` contents with JSON-escaped newlines, not base64):

```json
{
  "key_id": "APPLE_KEY_ID",
  "issuer_id": "APPLE_ISSUER_UUID",
  "key": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----"
}
```

Signing JSON (base64 values must be single-line encodings):

```json
{
  "certificate": "BASE64_OF_APPLE_DISTRIBUTION_P12",
  "password": "P12_EXPORT_PASSWORD",
  "profiles": {
    "guardian": "BASE64_OF_GUARDIAN_APP_STORE_MOBILEPROVISION",
    "teacher": "BASE64_OF_TEACHER_APP_STORE_MOBILEPROVISION"
  }
}
```

The `.p12` must contain the private key and an unexpired Apple Distribution certificate from team `SQFU4GGCX2`. Both profiles must include that certificate, match the exact bundle IDs above, and be **App Store distribution** profiles. Development, ad-hoc, wildcard, expired and enterprise profiles are rejected. Enable Push Notifications for both identifiers, then regenerate profiles if capabilities changed. Keep existing Firebase iOS registrations and APNs configuration; the App Store Connect API key is separate from the Firebase/APNs key. See [Apple push notifications](apple-push-notifications.md).

Create both App Store Connect app records before the first upload. Complete agreements, app information, privacy declarations, export compliance, screenshots, review contact and demo access as required. The workflow does not invent compliance answers or replace store metadata. References: [Flutter iOS deployment](https://docs.flutter.dev/deployment/ios), [Fastlane API keys](https://docs.fastlane.tools/app-store-connect-api/), [TestFlight uploads](https://docs.fastlane.tools/actions/upload_to_testflight/).

For invitation acceptance, tap the role-scoped invitation link (`https://app.edayaplus.com/invite/guardian/...` or `/invite/teacher/...`) to open EDaya or EDaya Prof directly via Universal Links. Enable **Associated Domains** on both App IDs before regenerating App Store provisioning profiles.

## Build versions and evidence

Marketing versions come from each v2 app's `pubspec.yaml` (for example `1.0.0`). Increase them before the next public App Store version. Testing and live releases share one `storeBuild` counter, which advances by one per release attempt. The iOS build number is `1 + floor(storeBuild / 10000)`, `floor(storeBuild / 100) % 100`, and `storeBuild % 100`, joined with dots. For example, `21000001` and `21000002` produce `2101.0.1` and `2101.0.2`. Only a new approved dispatch can reserve a fresh number. The build fails if it would exceed `9999.99.99`. [Build number allocation](ci-setup.md#store-build-counter)

If existing TestFlight builds already have larger build numbers for the same marketing version, increment the app's marketing version before onboarding this workflow. Public release versions must be newer than the current public version. The workflow never lets Xcode silently change the selected build number.

Each `stage-ios_<app>-<run_id>-<attempt>` artifact contains one signed IPA and its manifest. The qualification report records both hashes. The upload receipt artifact includes the signed manifest and the processed build record. Production review jobs restore these records, match them to the qualification report, and submit the exact processed build from App Store Connect. Each successful submission produces its own receipt.

If a delivery fails, inspect both apps in App Store Connect. Uploads and review submissions are per app. Resolve any existing review conflict before starting a new dispatch. Reruns cannot upload or submit. Apple must accept the marketing version for each app. A different build already in review for that version requires an operator decision in App Store Connect.

## Local verification

```sh
dart run melos run verify
cd tooling/apple
bundle install
bundle exec ruby test/release_test.rb
bundle exec fastlane lanes
```

`fastlane ios build` requires GitHub runner context, verified prepared inputs and real signing material. `fastlane ios upload_beta` and `fastlane ios submit` perform real store mutations. Without distribution credentials, local unsigned iOS compilation and tooling tests cannot verify the final App Store signing/export or Apple acceptance.
