# EDAYA Guardian

The family app for Android, iOS and the web. Home answers the family's questions and every screen opens from it.

It installs as “EDaya” and keeps the store identifiers of the version it replaced, so it updates that app.

## See it

```sh
flutter run -d <device>
```

Choose **Essayer la démo** on the sign-in screen. The demo is an invented family and sends nothing.

To run it on a local API, add `--dart-define=API_URL=http://127.0.0.1:<port>`. For an Android emulator, use `10.0.2.2` instead.

## The design

**No tab bar.** A family opens the app for one of a few questions. Home answers them; a tap gives the detail; Back returns to Home. The five-tab version was tried and dropped.

**The answer first.** Each screen puts one answer on the navy frame, in large type: what is left to pay, the average, the lesson in progress. The pale sheet under it explains.

**The child is always named.** The frame shows whose record is open. Siblings of the same school are one tap away on Home, and other schools and years are in the picker.

**Words a family uses.** “Dans 3 jours”, “FCFA”, “Reste à payer”. A failed read says “Indisponible”. It never shows zero.

**Colour means something.** Green, amber and red are states, always with an icon and a word.

| Screen | What it shows |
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

`packages/edaya_shared/lib/mobile_design.dart` holds the frame, sheet, tiles, rows, states and theme. Teacher uses them too, and shared screens such as Messages take this look from the theme.

## Check it

On the web, labels are readable from the start. Screen readers and browser tests can use every screen. Give each control a name that tells it from the others on the page.

```sh
flutter test --exclude-tags 'integration || design-review'
```

`test/demo_screens_test.dart` opens every screen on the demo in French and English, at 200% text and on a tablet.

`test/integration` runs the family's journeys on a real local API. In `edaya_backend`:

```sh
cargo xtask serve --demo --label guardian --port 14996
```

The first line it prints holds the paths of the mailbox (`otp`) and the clock (`clock`). Then, here:

```sh
EDAYA_INTEGRATION_TESTS=1 EDAYA_API_URL=http://127.0.0.1:14996 \
EDAYA_TEST_OTP_FILE=<otp> EDAYA_TEST_CLOCK_FILE=<clock> \
flutter test -j 1 --tags integration --dart-define=TEST_OTP_ACCESS=true test/integration
```
