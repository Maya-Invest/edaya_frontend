# Guardian and Teacher updates

Both live mobile apps check for a required update before mounting the session,
including when a saved session exists or the user leaves the demo. The offline
demo and web skip discovery. The app checks again on **Retry** and when the
update screen resumes. Installing a replacement normally restarts the app.
No minimum is stored on the device. An admitted session keeps its current
workspace until the next launch.

## Discovery

An anonymous `GET /auth/edaya/methods` uses the active API origin without
redirects. The client sends `X-Edaya-Client: native`, `X-Edaya-App` (guardian
or teacher), `X-Edaya-Platform` (ios or android) and `X-Edaya-Build` (positive
decimal, up to 2147483647, no leading zero). Android reports the installed
versionCode including the Play base. For iOS, reverse the [Apple build
allocation](../../tooling/apple/release.rb) in CFBundleVersion. A build
`a.b.c` reports `(a - 1) * 10000 + b * 100 + c`, so `2.3.4` reports
`10304`. A direct decimal build reports its own number.

| Situation | Result |
| --- | --- |
| HTTP 200 with a valid `X-Edaya-Upgrade-Minimum` above the installed build | Show the localized update screen and the fixed store link |
| Equal or newer build, disabled or unverified rule, absent or malformed minimum | Continue startup |
| No valid installed build, unsupported platform | Skip the extra request |
| Discovery unavailable, non-200 or longer than four seconds | Continue startup |
| Store fails to open | Show instructions for manual lookup and allow another attempt |

All ordinary sign-in, authorization and grant checks still apply. Only the
server selects a minimum. The client ignores store URLs from the network.

## Before enabling a minimum

Keep each rule off until the release owner checks the installed replacement.
Use the Rust runbook in `edaya_backend/docs/mobile-upgrades.md` for activation
and suspension. Record the environment, app, platform, exact minimum and
obtainable build, signing identity, distribution track, eligible devices,
regions, rollout, test result and approving owner for each combination.

| App | Google Play | Apple App Store |
| --- | --- | --- |
| Guardian | [ca.mayainvest.edaya.guardian](https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.guardian) | [EDaya 6834685070](https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA) |
| Teacher | [ca.mayainvest.edaya.teacher](https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.teacher) | [EDaya Prof 6834696139](https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA) |

These are the existing invitation destinations. Verify each button on a
device in the affected audience, install from the destination, sign in and
reopen a valid invitation. Keep enforcement off if the listing cannot provide
the required build, including for TestFlight, internal or phased distribution.
Suspend the affected rule if availability changes. Verify Retry works and the
other combinations retain their previous behavior.

## Older installations and temporary hosts

Unreported versions continue through ordinary API checks. Older binaries
cannot gain this screen remotely. A user with a retired API target may have
no in-app path to the replacement. Provide verified store instructions and
the support contact on the public site and through authorized school channels.
Help users update in place, sign in again and obtain a fresh invitation for an
expired or invalid link. Never request login codes or invitation credentials.

Before removing the temporary host, test updates from old signed builds with
a saved temporary address on both platforms. Verify canonical discovery,
fresh sign-in and links. Review remaining traffic by host and version,
including unreported clients. Keep maintenance controls on every entry
point and defer retirement until supported users have a working path and
the owner records the disposition of remaining versions.

## Local verification

In the matched Rust checkout run `cargo xtask build fixtures` and
`node tooling/cloudflare/mobile-upgrade-test.mjs --serve`. The isolated
fixture enables only Guardian Android below 42. From
`packages/edaya_shared` set `EDAYA_UPGRADE_TEST_ORIGIN` to the printed
loopback origin and run `flutter test test/mobile_upgrade*_test.dart`.
Stop the fixture afterwards. Widget tests simulate store handoff. A real
device installation remains a separate release check.
