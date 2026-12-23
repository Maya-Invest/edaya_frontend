# Replay the seeded Staff workflows

The [validation report](../../tracker/live.md) maps each workflow to a script and the milestones it covers. Run the commands below from the mobile repository root with the sibling Rust and Svelte checkouts available. In linked trees set `EDAYA_RUST_ROOT` and `EDAYA_LEGACY_ROOT` to their absolute paths. Use the repository's Flutter SDK, Bun, Python 3 and the Rust fixture toolchain.

```sh
(cd ../edaya_backend && cargo xtask build fixtures)
flutter pub get
cd apps/staff
npm ci --ignore-scripts
npx playwright install chromium
flutter build web --debug --no-pub --no-web-resources-cdn --no-wasm-dry-run \
  --output=build/staff-live --dart-define=API_URL=http://127.0.0.1:14981 \
  --dart-define=TEST_OTP_ACCESS=true
python3 -B tool/live/replay.py
```

To repeat a single suite from `apps/staff`, run `python3 -B tool/live/replay.py grading`. Supply several names to run a subset in order. Run a filtered browser check with `python3 -B tool/live/replay.py routes --only R003 R023D R112`. The [route cases](routes.json) give the start address, exact final address and expected content for each ID. Keep the selected ports free. A suite fails if the worker cannot bind its own port or the fixture directory is outside the temporary root.

For a visual check of the synthetic demo, set `STAFF_ROUTE_CAPTURES` to a local directory when running the `routes` suite. Each passing case saves a viewport screenshot named after its milestone, such as `R076.png`. By default the suite saves no screenshots.

Use `workspace` to check the browser history within one running app. Its [inspection journey](workspace.mjs) opens a student from Dashboard through Students. Cancel returns to the profile, Close returns to Students, then browser Back and Forward revisit Dashboard and Students. It also checks Escape with unsaved changes, both discard choices, and Back and Close from a linked guardian. The [navigation widget tests](../../test/staff_navigation_test.dart) cover the full route registry, transitions, reduced motion and the 1024 px breakpoint.

| Suite | Worker | What changes in the disposable demo |
|---|---:|---|
| calendars | 14980 | Create four school events and check month groups and class week navigation in English at 1440 and 390 px and in French dark mode at 1179 and 768 px. Set `STAFF_ROUTE_CAPTURES` to save both screens at each width. |
| routes | 14980 | Open 80 route cases in new Flutter documents, verify redirects, rendered data and successful Rust requests. Uses the historical inbox seed. |
| lists | 14983 | Toggle the Students column in the class list, then reveal the last two of 52 seeded fees without reloading the catalog. |
| admission | 14984 | Test root, sign-in, demo selection, the legacy invitation link and provisioning with a lost response. |
| changes | 14980 | Add, edit and remove a chapter from a class. Preview a permission change, save it and check its effect on a staff member. |
| families | 14982 | Collect feedback from ten guardian accounts, verify anonymous moderation and publication, reload a draft announcement and reply to a guardian. |
| menu | 14980 | Fold School, reload, find a hidden link, clear search and open the seeded student directory using the sidebar, rail and phone drawer. Open Filter, select pending portraits, check the count, reset with the icon and switch to List from Table actions. |
| workspace | 14980 | Switch school years, navigate dashboard destinations, inspect a student and linked guardian, manage invitations and access, edit calendar entries and review support grants. |
| pupils | 14980 | Enroll and transfer pupils, edit profiles, publish portraits and retry a partial card batch. |
| recovery | 14980 | Recover a failed billing run, then submit a portrait as a guardian and review it as staff. |
| teachers | 14984 | Create a teacher, use the local invitation mailbox, schedule and move lessons, issue and void documents. |
| invitation | 14984 | Enforce terms and factor enrollment. The Rust terms parser reads two local HTML inputs. |
| attendance | 14983 | Submit and correct attendance and lessons, resolve an incident and download the resulting documents. |
| grading | 14982 | Enter and review marks, publish and revise reports, check histories and download PDFs. |

The runner starts one fresh Rust worker per suite and stops it on exit. Its fixture and local mailbox live in a temporary directory. Playwright serves the compiled Flutter assets from disk and replaces the compiled loopback API origin in memory. It connects to the selected worker for authentication, reads, commands and downloads. There is no need to start the manual preview. Browser tests use local test identities and local delivery. Keep generated captures in the ignored `.ci-evidence` directory.

The runner exits on failure. It does not change [milestone status](../../tracker/guide.md). Record the action and independent result after reviewing the run.
