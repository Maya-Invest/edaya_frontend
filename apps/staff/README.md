# EDAYA Staff

The school workspace in Flutter for the web. It covers every feature of the Svelte Staff app, which remains in service, and shares its design with [Admin](../admin/README.md).

[PARITY.md](PARITY.md) lists what each Svelte page became, what was added and what the API does not allow yet.

## See it

Start the demo school in `edaya_backend`:

```bash
cargo xtask serve --demo --label staff --port 14995
```

The first line it prints names a folder. Sign-in codes arrive in its `otp.jsonl`. Then, here:

```bash
flutter build web --profile --dart-define=PRODUCTION=false --dart-define=API_URL=http://127.0.0.1:14995 --no-web-resources-cdn
```

```bash
python3 tool/serve.py build/web 14177
```

Open <http://127.0.0.1:14177> and sign in as one of the invented people:

| Address | Role |
| --- | --- |
| `a.kone@ecole-ci.edaya.dev` | Owner |
| `j.aka@ecole-ci.edaya.dev` | Principal |
| `f.assi@ecole-ci.edaya.dev` | Deputy principal |
| `m.zongo@ecole-ci.edaya.dev` | Supervisor |
| `p.gbe@ecole-ci.edaya.dev` | Staff member with few rights |

## Check it

```bash
flutter analyze
```

```bash
flutter test
```

Without a server, the tests replay answers recorded from the demo school. They open every page and every tab of its first record, in both languages, on a computer and on a phone, for a person with every right and one with few. They also check lost answers, refusals, double taps, unsaved text and old addresses.

### Against the real API

The tests in `test/live` and `test/live_press` need the demo server above. They change records, so they refuse to run anywhere but `127.0.0.1`. Start a fresh demo server for each run, including a rerun of a single test. The room test books a lesson and the publication test consumes eight seeded drafts. Give each its own fresh server when running them separately. Discard the server after the run.

```bash
EDAYA_API_URL=http://127.0.0.1:14995 EDAYA_TEST_OTP_FILE=<folder>/otp.jsonl flutter test test/live
```

| Tests | What they do |
| --- | --- |
| `test/live/pages_*` | Open every page and tab. `EDAYA_WHO=p.gbe` chooses the person, `EDAYA_SHOTS=<folder>` keeps pictures |
| `test/live/flow_*` | Do the real work, then read the result back from the API |
| `test/live_press` | Press every button on every page. Takes about six minutes |
| `test/live/record_test.dart` | With `EDAYA_RECORD=1`, records the answers again. Do it on a fresh server after the API changes |

### Check payment recovery

Run **each** file in `test/live_recovery` separately with the two local environment variables above and a fresh disposable school for each command. The scenarios reuse the same bills.

```sh
flutter test test/live_recovery/flow_half_payment_test.dart
flutter test --dart-define=EDAYA_PAYMENT_AMOUNT=25000 test/live_recovery/flow_half_payment_test.dart
flutter test --dart-define=EDAYA_PAYMENT_AMOUNT=75000 test/live_recovery/flow_half_payment_test.dart
flutter test test/live_recovery/flow_unsent_test.dart
flutter test test/live_recovery/flow_refund_test.dart
```

The default amount is 37,500 XOF on a 75,000 XOF bill. Use `--dart-define=EDAYA_STOP_AFTER_RECEIPT=true` to inspect the first payment in another client before testing a deliberate second instalment.

If a payment or refund loses its response, return to the same tab, account, school and year. Choose **Check payment**. This reads the original ID. A valid payment opens without another collection. Only an empty result offers **Retry payment**, which checks again before sending the original values with the same ID. Cancel leaves the pending transaction available. Resolve it before closing the tab, switching sites or recording another payment. If the original tab or its storage is gone, verify the ledger independently before continuing.

### Inspect it with Levit DevTools

`lib/main_inspect.dart` opens the app with Levit DevTools attached. It refuses to start outside debug mode or against anything but a local API.

```bash
flutter run -d chrome --web-port 14177 --web-hostname 127.0.0.1 -t lib/main_inspect.dart --dart-define=API_URL=http://127.0.0.1:14995
```

## The design

**One frame.** Navigation stays on the left in groups that follow how a school works: the day, people, school life, money, exchanges, the school itself. A page you cannot open is not listed.

**There is always a way back.** Any link that leaves a page puts the page you came from above the next heading, with its filters and its record. Choosing in the menu starts afresh. `Nav.trail` keeps it.

**Every page works the same way.** A list, its filters, and a panel for the record you opened. Forms open in that panel, so the list stays in view. The address holds the filters, the record and its tab, so any view can be shared or bookmarked.

**A class is a place.** Students, timetable, attendance, assessments, teaching and report cards are tabs of the class, in the order of a school day. Moving to the next student keeps the tab and the term.

**Today says what needs someone.** It lists what is late or waiting, the most serious first, and each line opens the exact list. Subjects without a teacher are among them, and the class is where one is named.

**Rare work goes one step at a time.** Imports and timetables are whole pages that ask one question per step. Nothing is written before the person has seen what will be. The steps stay in sight above, Previous and Continue below. `StepPage` draws them.

**Set-up keeps its sections beside the page.** They follow the order a school prepares its year; lists that hardly change come last.

**One school year at a time.** It is chosen under the school's name and nowhere else.

**Alarms stay quiet until there is one.** Balances are checked in Billing, which says something only when one does not match.

**Peek.** A name inside another record opens a short card over the page, so nothing typed is lost.

**A record is read in cards.** Each part of a record is a titled card (`SectionCard` in an `Inspector(cards: true)`), and thin lines (`Ruled`) separate the rows inside it. A card never holds another card. What acts on one part sits in that card; what acts on the whole record sits in the panel's header, by its name: beside it when there is room, under it otherwise. Only a form keeps its buttons at the foot, where it is finished. Previews and forms stay flat.

**Small blue words name a group.** `GroupName` and grouped rows use them, and they never open anything. A small label that opens something carries an arrow instead. The open section and the open row share one mark: a tint and a bar on the left.

**A page of fixed width stands in the middle,** with its heading and its buttons (`Workbench.maxWidth`): the agenda, imports and timetables.

**Names, not ids.** The API returns ids beside most records. The app looks names up once and shares them.

**It protects what people type.** Leaving an unsaved form asks first, and a draft survives a reload. Sending again after a lost connection repeats the same request, so nothing is applied twice. If someone else changed a record, the form says so.

**School time.** Days and hours are those of the school, whatever the computer says.

## Where things are

| Folder | Holds |
| --- | --- |
| `packages/edaya_workbench` | The design system, shared with Admin |
| `lib/core` | Session, addresses, names, list behaviour, dates and money |
| `lib/app` | Navigation, routes, search, peek |
| `lib/features` | One folder per section |
