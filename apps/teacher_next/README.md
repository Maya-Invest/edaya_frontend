# EDAYA Teacher, new design

A proposal for the teacher app. It does everything the current Teacher does, on the current API, with a different structure: Home says what is happening and what is left to do, and every screen opens from it.

It stands beside `apps/teacher`, which keeps its own design. It installs as “EDAYA Prof Next” with its own identifiers, so a phone can have both.

## See it

```sh
flutter run -d <device>
```

Choose **Essayer la démo** on the sign-in screen. The demo is an invented school, on a Tuesday at 10:15 in the middle of a lesson. It sends nothing.

To run it on a local API, add `--dart-define=API_URL=http://127.0.0.1:<port>`. For an Android emulator, use `10.0.2.2` instead.

## Not set up

- **Push.** The new identifiers have no Firebase registration. The app still holds the Firebase settings of the current Teacher.
- **Google, Apple and other social sign-in.** They need the new identifiers registered with each provider. Email and phone codes work.
- **Release.** No signing, store entry or CI job.

If this design replaces the current one, it takes over that app's identifiers and none of this is needed.

## The design

**The lesson comes first.** A teacher opens the app standing in front of a class. Home puts that lesson on the navy frame with the roll one tap away, and the rest of the day drawn to scale under it.

**Work left is a list, not a search.** Rolls, logbooks, marks and report comments still to finish sit together under “À terminer”, across all classes. Each one opens the very thing it names, and leaves the list when it is done.

**No class to choose first.** The current app shows one class at a time. Here Home and the calendar show them all, and a class is a page of its own. Pages about one class and subject name it on the frame, with a button to change it.

**The next step sits under the thumb.** Every page that asks for work has one bar at the bottom with the action to take next. It stays in place while the list scrolls.

**Nothing is lost.** Unsent work says so on the page it belongs to and on the profile. A form with changes asks before closing.

| Screen | What changed |
| --- | --- |
| Home | The current or next lesson, the day to scale, what is left to do, then the classes with their next lesson and progress |
| Calendar | The week marks the days with lessons. A day is a timeline that says which rolls and logbooks are missing |
| Past lessons | All classes together, with a filter for what is still to finish |
| Lesson | Two steps, roll and logbook, each with where it stands |
| Roll call | Present and absent on each row; a note, a late arrival or an early departure open from the student’s name. One tap marks everyone left as present, the next one finishes. One student at a time stays available |
| Logbook | Read as families will read it. The note and each chapter open in their own sheet |
| Class | Next lesson, marks, curriculum, reports and the students, on one page |
| Student | Results, attendance and incidents for the subject, and a message to the family |
| Marks | What is still to finish first, then what was handed in. Periods are one tap away |
| Mark sheet | Scores typed down the list, then save and submit in the same place. A submitted mark opens its details and a correction |
| Averages | Every student with a mark and rank. Opening one leads to the report comment |
| Report cards | How many comments are written, and “save and next” down the class |
| Incidents | By class, each with its students, facts and follow-ups |
| Messages | Conversations open on a page of their own, on the newest message |
| Account | Whether all work has reached the school, then profile, signature and settings with their current value |

It uses the same components as the [new Guardian design](../guardian_next/README.md), from `packages/edaya_shared/lib/mobile_design.dart`.

## Check it

```sh
flutter test --exclude-tags 'integration || design-review'
```

`test/demo_screens_test.dart` opens every screen on the demo in French and English, at 200% text and on a tablet in the dark.

`flutter test --tags design-review` saves a picture of each screen under `design-review/`.

`test/integration` runs a teacher's work on a real local API. In `edaya_backend`:

```sh
cargo xtask serve --demo --label teacher-next --port 14998
```

The first line it prints holds the paths of the mailbox (`otp`), the clock (`clock`) and the access policy (`subjects.json`, in `directory`). Then, here:

```sh
EDAYA_INTEGRATION_TESTS=1 EDAYA_API_URL=http://127.0.0.1:14998 \
EDAYA_TEST_OTP_FILE=<otp> EDAYA_TEST_CLOCK_FILE=<clock> \
EDAYA_TEST_POLICY_FILE=<directory>/subjects.json \
EDAYA_CALENDAR_REFERENCE_DATE=2026-09-17 \
flutter test -j 1 --tags integration --dart-define=TEST_OTP_ACCESS=true test/integration
```
