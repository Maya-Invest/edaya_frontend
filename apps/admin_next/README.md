# EDAYA Admin, alternative design

A proposal for the platform administration app in Flutter. It has every feature of the Svelte admin, uses the current API as it is, and is meant to be the model for Staff.

It stands beside `apps/admin` and outside the pub workspace, so it resolves its own packages and repeats the Levit lint rules in its `analysis_options.yaml`.

## See it

The demo runs the whole product on invented schools. It needs no server and sends nothing.

```sh
flutter build web -t lib/main_demo.dart --no-web-resources-cdn -o build/demo
python3 tool/serve.py build/demo 4180
```

Open <http://localhost:4180>. Changes last until you reload.

- `/?as=support` opens it with a support agent's permissions
- `/login` starts signed out. The code is always `246810`. `setup@…` sets up an authenticator, `totp@…` asks for one, `new@…` offers an account and `stranger@…` refuses it

`lib/main.dart` is the real app. It never imports the demo.

## Check it

```sh
flutter analyze
flutter test
```

The tests open every page in both languages at three widths, with and without a record, and drive the main tasks through the demo backend.

### Against the real API

`test/live` opens every page and makes every change on a disposable local API, then reads the result back. It suspends schools and ends sessions, so it refuses to run anywhere but `127.0.0.1`. Without a server it is skipped.

In `edaya_backend`:

```bash
cargo xtask serve --label admin --port 14995
```

The first line it prints holds the mailbox path (`otp`). Then, here:

```bash
EDAYA_API_URL=http://127.0.0.1:14995 EDAYA_TEST_OTP_FILE=<otp> flutter test -j 1 test/live
```

`shapes_test.dart` compares every answer with the demo's, so the demo stays honest.

### Inspect it with Levit DevTools

`lib/main_inspect.dart` opens the demo with Levit DevTools attached, so it only ever shows invented schools. It refuses to start outside debug mode, and neither the app nor the demo loads it.

```sh
flutter run -d chrome --debug -t lib/main_inspect.dart
```

Open Flutter's DevTools link, enable **levit_devtools** under Extensions and select State Explorer, Tasks or Timeline. In VS Code, choose **Admin redesign demo · Levit DevTools**.

To inspect it through MCP as well, start the relay as described in the [workspace guide](../../README.md#mcp), choose **Admin redesign demo · Levit DevTools + MCP** and select the `edaya-admin-next-demo` session. It uses the current admin's address, `http://127.0.0.1:14176`, which the relay already accepts, so inspect one of the two at a time.

## The design

**One place for navigation, one for work.** The navy frame never changes. The pale sheet with the rounded corner holds the work.

**Every page works the same way.** A list, its filters, and a panel for the record you opened. Forms open in that same panel, so the list stays in view and nothing covers it. The address holds the filters, the page and the open record, so any view can be shared or bookmarked.

**The school crest.** Each school has a ring with its initials. While a school sets up, the ring fills with its progress. When it is suspended, a red bar taken from the logo crosses it. The same crest appears wherever a school does.

**Names, not ids.** The API returns ids beside most records. The app looks the names up once and shares them.

**Colour means something.** Blue is action. Green, amber and red are status, always with an icon and a word. Crests never use amber or red.

**Built for repeated work.** `Ctrl K` or `⌘K` finds a school or page from anywhere, `/` goes to search, and the arrows walk through records while the panel follows.

**It protects what people type.** Leaving an unsaved form asks first. A retry after a lost connection reuses its request, so nothing is done twice. If someone else changed a record, the form says so and never overwrites their change.

## Feature parity

| Svelte admin | Here | Added, from the same API |
| --- | --- | --- |
| Overview | Overview | Work to do, listed by name |
| Schools (`/tenants`) | Schools | Rules in force, recent activity, links to the school's records |
| Organizations tab | Organizations | How many schools each has |
| Creation invitations tab | Creation invitations | Why an email was not delivered |
| Support cases | Support cases | Data reading inside the case |
| Support access tab | Temporary access | |
| Operations, notifications | Notification deliveries | What was sent, and a timeline per channel |
| Operations, jobs | Background jobs | Retry every eligible job on the page |
| Operations, accounts | Account lookup | |
| Activity | Admin activity | Grouped by day |
| Operators (`/users`) | Operators | Filter by permission |
| Integrations | Integrations | Named permissions |
| Settings | Settings | One section at a time |
| My account, sign-in | My account, sign-in | |

Old addresses redirect to their new place.

One thing is left out on purpose: the colour theme that is not EDAYA's.

## Using it for Staff

`lib/ui` knows nothing about administration, the API or sessions. Staff can take it as it is: theme, controls, forms, record lists, panels, charts and crests. `lib/core/listing.dart` and `lib/features/shared/listing_bench.dart` are the pattern for a page, and need only a different session.

| Folder | Holds |
| --- | --- |
| `lib/ui` | The design system |
| `lib/core` | Session, addresses, names, list behaviour |
| `lib/app` | Navigation, routes, search palette |
| `lib/features` | One folder per section |
| `lib/demo` | The invented backend, shared with tests |
