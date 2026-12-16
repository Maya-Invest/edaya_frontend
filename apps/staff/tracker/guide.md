# Working on a Staff milestone

Open the [tracker](README.md), select an ID and read its Svelte files, prerequisite routes, actions and journeys. The authored inputs are [plan.txt](plan.txt), [journeys.txt](journeys.txt), [live.json](live.json) and individual records in `evidence/`. The index, area pages and journey report are generated. Regeneration leaves the inputs untouched.

## How to read the order

Each row of the plan has a permanent ID, an exact route pattern, space-separated prerequisite IDs, a title and a minimum scope to verify. The only dependency-free route is sign-in. A heading groups related work for reading. It adds no implicit dependencies. IDs survive reordering. Give new routes new IDs.

A prerequisite means the implementation depends on a page, shared behavior or a destination that must already work. **Requires** lists every direct prerequisite by ID and URL. **Unlocks** lists the reverse edges. Some routes require several predecessors. The order always picks the earliest eligible row in the plan. An independent route can proceed as soon as all its prerequisites are verified. The ordering does not grant a runtime permission.

For example, [R015](attendance-and-incidents.md#r015) depends on the class student profile [R021](guardians-and-students.md#r021) and school student attendance [R104](attendance-and-incidents.md#r104). That attendance tab needs both daily and session attendance. Run the route command below to expand the entire chain. [J08](journeys.md#j08) and [J09](journeys.md#j09) test the two flows.

Review may begin before the predecessors are ready. Implementation confirmation requires them all. The shell covers the account overlay, context switches and access handling. The existing Dashboard stays available during migration. Full Dashboard approval comes after the destinations of its actions. Journeys check links in both directions without introducing circular build dependencies.

## Record the five steps

Use Bun from the mobile repository root with the sibling frontend checkout available. The example starts the login review. The start command creates an empty record once and refuses to overwrite an existing one.

```sh
bun apps/staff/tool/tracker.mjs --route R015
bun apps/staff/tool/tracker.mjs --start R128
```

Edit `apps/staff/tracker/evidence/R128.json`. After each review, record the findings and references, increase `confirmedThrough` by one, then regenerate and check. Enter a reason in `blocker` for a missing operation, unresolved source discrepancy or regression. A blocked milestone stays open.

| Step | Required evidence |
|---|---|
| 1 · Assess | Inspect rendered Svelte and source, including parent layouts and shared actions. Record the source revision, role, grants, states and links to synthetic captures. Inspect repeated facts, disabled inputs acting as labels, full-screen popups and other usability problems separately. Explain a clean result. |
| 2 · Plan fixes | Give each finding a change and an observable acceptance criterion. Show a fact once in its proper context, use selectable labelled text, bound short dialogs and give long workflows a route. Preserve legitimate editing locks. |
| 3 · Plan placement | Name the Flutter feature, page, tab, reusable controls, controller, scope and disposal boundary per [spec.md](../spec.md). Trace URL keys, grants, reads, writes, revisions, files and failures to the Rust backend. |
| 4 · Implement | Link the implementation and record results for controller, widget, direct URL and isolated Rust tests. Cover stale replies, restoration, role changes, mutations and retries as applicable. Use the Admin pack and scope-owned Levit controllers. |
| 5 · Compare | With matching synthetic data, compare Svelte and Flutter side by side. Record the improvement, Impeccable and Emil findings and functional parity. Cover English and French, narrow and desktop widths, themes, enlarged text, keyboard focus, Back and reload. Link each QA and modal result plus any additional behavior found in step 1. |

Use an observed outcome and evidence reference for each check. For an inapplicable check, give a specific reason. For example, a redirect has no visual surface of its own. Check the final destination, query, grant, history and absence of side effects. Confirm the visual comparison on the destination. Do not store account secrets, invitation tokens or personal data. Keep generated captures in the ignored evidence directory.

The checker requires the fields and dependency order. Human review determines whether the evidence demonstrates improvement and parity. A previous pilot, a successful build or a nonempty text field alone cannot establish that.

```sh
bun apps/staff/tool/tracker.mjs --write
bun apps/staff/tool/tracker.mjs --check
bun test apps/staff/tool/tracker.test.mjs
```

Use `--start J05` for a [journey](journeys.md). Record the observed result, then set `confirmed` to true only after all its listed routes pass. Release review requires every route, the shared shell and every journey. Deployment remains separate.

## Reopen and verify a workflow

Every completed route and the shell must have a seeded check. The five original steps record the migration review. The [seeded validation report](live.md) records the extra checks needed for workflows that previously relied on isolated tests. A route needs both the original review and every assigned live result to count as verified. A journey also waits for all its routes. Reopening a check keeps the earlier evidence intact.

1. Add a workflow key, its exact route and journey IDs, and its task to [live.json](live.json). Reference that key in each linked evidence record’s `seededChecks` array. The checker rejects missing links in either direction. A route using `tool/live/routes.mjs` must also have its concrete input, destination and expected content in [routes.json](../tool/live/routes.json).
2. Remove the workflow’s `result` when its coverage is in doubt. Keep the key and IDs. Add a short `note` about the missing evidence and run `--write` to show **Reopened** on every affected milestone.
3. [Run the relevant browser suite](../tool/live/README.md) against a fresh synthetic Rust school. Exercise the action and verify the outcome with a separate read, user session, reload or downloaded file. A mocked transport alone cannot close a live check.
4. Record `worker`, `action`, `readback` and the replay script path in `result`. Remove the note. Regenerate the tracker and run the checks above. The checker validates references and completeness. It cannot attest to execution or the quality of a result.

## Coverage boundaries

- The inventory scans the real [Svelte routes](../../../../edaya_frontend/apps/webapp/src/routes/) and attaches page components, loaders, inherited layouts and the error view. Route groups disappear from browser paths. A base and parameterized address sharing one optional page have separate IDs when there is no dedicated index. A D suffix denotes the parameterized branch. A separate list page owns the empty ID when one exists. Nested detail tabs require a real record. Test missing and invalid IDs without creating another feature.
- Catch-all compatibility handlers keep their Svelte patterns. Test empty, known nested and unknown tails. Their prerequisite lists enumerate supported destinations. Hosted account linking and the local loader both belong to R125.
- The [navigation catalog](../../../../edaya_frontend/apps/webapp/src/lib/navigation/nav-catalog.ts) supplies sidebar hints. Check effective grants in the source and Rust. The [modal catalog](../../../../edaya_frontend/apps/webapp/src/lib/modal/route-modal-catalog.ts) identifies possible URL actions. Record allowed and denied combinations for the current tab. A match alone never authorizes a command.
- The [QA matrix](../../../../edaya_frontend/apps/webapp/scripts/qa-template-matrix.ts) is reconciled to the [registered scenarios](../../../../edaya_frontend/apps/webapp/tests/integration/features.json). Auth and onboarding checks have stable IDs derived from their descriptions. Shell and multi-account scenarios belong to S001. The two invitation acceptance checks use the token route even though the QA matrix abbreviates it to `/invite`. The French action descriptions retain their source wording. Compare older test expectations with current code before certifying a result.
- The [pre-port review](../../../docs/reference/staff-pre-port.md) and [source map](../../../docs/reference/staff-source-map.md) identify additional audit candidates. Paths such as `/school` and `/classes` have no standalone page here. Cover namespace handling in S001. Keep the school activity log absent unless a source route and Rust operation exist. The delivery log is separate. The design specimen is development only.
- Run `--check` after frontend changes. Missing and orphan routes, duplicate keys, unknown dependencies, cycles, unassigned scenarios, unsupported entries and stale generated reports fail validation. If evidence no longer matches the declared scope, use `--template ID` to print the new shape, reconcile the changed checks and revalidate affected steps. Check implementation changes manually even when route paths and QA descriptions are unchanged.
