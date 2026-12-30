# EDAYA Guardian, new design

A proposal for the family app. It does everything the current Guardian does, on the current API, with a different structure: Home answers the family's questions and every screen opens from it.

It stands beside `apps/guardian`, which keeps its own design. It installs as “EDAYA Next” with its own identifiers, so a phone can have both.

## See it

```sh
flutter run -d <device>
```

Choose **Essayer la démo** on the sign-in screen. The demo is an invented family and sends nothing.

To run it on a local API, add `--dart-define=API_URL=http://127.0.0.1:<port>`. For an Android emulator, use `10.0.2.2` instead.

## Not set up

- **Push.** The new identifiers have no Firebase registration. The app still holds the Firebase settings of the current Guardian.
- **Google, Apple and other social sign-in.** They need the new identifiers registered with each provider. Email and phone codes work.
- **Release.** No signing, store entry or CI job.

If this design replaces the current one, it takes over that app's identifiers and none of this is needed.

## The design

**No tab bar.** A family opens the app for one of a few questions. Home answers them; a tap gives the detail; Back returns to Home. The five-tab version was tried and dropped.

**The answer first.** Each screen puts one answer on the navy frame, in large type: what is left to pay, the average, the lesson in progress. The pale sheet under it explains.

**The child is always named.** The frame shows whose record is open. Siblings of the same school are one tap away on Home, and other schools and years are in the picker.

**Words a family uses.** “Dans 3 jours”, “FCFA”, “Reste à payer”. A failed read says “Indisponible”. It never shows zero.

**Colour means something.** Green, amber and red are states, always with an icon and a word.

| Screen | What changed |
| --- | --- |
| Home | The school day drawn to scale with a line for now, the next assessment, then tiles that show figures instead of links |
| Calendar | The week marks the days with lessons, an assessment or an absence. A day is a timeline with its free time named |
| Attendance | Totals first, and a filter for absences and late arrivals |
| Lesson | Time and presence first, then what was done in class. An assessment shows its coefficient and scale |
| Results | The average first, marked provisional or published. Strongest and weakest subjects, then all of them |
| Subject | Every mark with its coefficient and comment, nothing to unfold |
| Curriculum | Subjects compared by progress. A subject shows its chapters as a path |
| Logbook | Lessons by month, latest first |
| Fees | What is left first, then what to pay next, what was paid, and what is settled |
| Messages | Conversations open on the newest message. Notifications and questionnaires stay on the same screen |
| Questionnaires | Titled by subject, with the teacher and class under it |
| Child, account | One card per kind of information. Settings show their current value |

`packages/edaya_shared/lib/mobile_design.dart` holds the frame, sheet, tiles, rows, states and theme. Teacher can use them as they are. Shared screens such as Messages take this look only inside this theme, so the current Guardian and Teacher do not change.

## Check it

```sh
flutter test --exclude-tags 'integration || design-review'
```

`test/demo_screens_test.dart` opens every screen on the demo in French and English, at 200% text and on a tablet.

`test/integration` runs the family's journeys on a real local API. In `edaya_backend`:

```sh
cargo xtask serve --demo --label guardian-next --port 14996
```

The first line it prints holds the paths of the mailbox (`otp`) and the clock (`clock`). Then, here:

```sh
EDAYA_INTEGRATION_TESTS=1 EDAYA_API_URL=http://127.0.0.1:14996 \
EDAYA_TEST_OTP_FILE=<otp> EDAYA_TEST_CLOCK_FILE=<clock> \
flutter test -j 1 --tags integration --dart-define=TEST_OTP_ACCESS=true test/integration
```
