# Page brief and acceptance record

Copy this file into the change review. Fill it in with synthetic data. Record untested cases explicitly.

## Intent

| Decision | Answer |
| --- | --- |
| App, route, pack version and spec section | |
| Actor, minimum grant, permitted scope and restricted case | |
| Task, main action and visible result | |
| Existing recipe, closest reference page and shared components | |
| Data owner, stable row identity, typed sort and continuation policy | |
| URL keys and what Back, refresh and dismissal restore | |
| Surface, named exception, foreground owner and scroll owner | |
| Related Back, chain Close, missing origin and revoked grant | |
| Dirty dismissal, duplicate submit and saved-but-stale read retry | |
| Save boundary, revision and conflict recovery | |
| English and French headings, action and longest label | |

## Layout

| Condition | Expected | Observed and evidence |
| --- | --- | --- |
| Wide and centered | Compare title, toolbar, results, loaded count and final action | |
| Last width before transition | Compute window minus navigation and insets, then check local constraints | |
| First width after transition | Check wrapping, keyboard order and available actions | |
| 320 and 390 | Show scope and primary identity, expose all authorized actions | |
| 200% text and short window | Reach all controls, scroll dialog and restore focus | |
| Dark and light | Check actual ink, boundaries, focus and status pairs | |

## Behavior

- [ ] Initial, delayed and failed loads have appropriate feedback.
- [ ] Empty state and no matches have distinct recovery paths.
- [ ] Realistic long names, accents, large numbers, zero and unavailable values fit.
- [ ] Sort, filter, inspect and close return to the correct record.
- [ ] A newer scope wins when an old response arrives late.
- [ ] Unavailable grants never expose records, totals or actions.
- [ ] Validation, duplicate prevention, conflict and successful receipt work.
- [ ] Tab, reverse Tab, Enter, Space, Escape, focus return and screen reader output were reviewed.
- [ ] Motion respects the system setting. Status is readable without color.
- [ ] First and last field borders match. Check the rendered positions after translations, text scaling and validation.
- [ ] Table count, header and first record share the cell inset. Reset, sort and resize preserve the action target.
- [ ] Long IDs, paired translated badges and UTC time fit the measured grid. Requests and Failures sort separately. Verify neutral and active indicators on touch, pointer and keyboard.
- [ ] All list layouts append automatically. Test no total, duplicate or repeated continuation, retry, last batch, scroll restoration, keyboard escape and a query change mid-load.
- [ ] When tabs no longer fit, the same section remains expanded in the accordion. Check keyboard, Back, resize and deep links.
- [ ] One long translated value stacks the whole settings group, including the first row. An independent group stays paired if it fits.
- [ ] Editor outlines are at least 48. Check the 4, 12 and 24 gaps and the pinned footer with errors, busy state and translated actions.
- [ ] Lookup-only views explain scope before input. All-read-only collections omit Actions. A mixed-permission list stays aligned between batches.
- [ ] At 200% text in both languages the only language switch, values, errors, actions and shortcut behavior remain available.
- [ ] The grid or calendar uses its shared Syncfusion adapter. The agenda, today marker, date range and confirmation agree on the intended day and zone.
- [ ] Captures and tests use synthetic data. Evidence links and test commands are attached.

## Decision

Record the reviewer, date, checked revision, failing cases, owner of each exception, approval and removal condition.
