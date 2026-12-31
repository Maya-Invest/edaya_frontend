# Flutter Web app shell

> **Archived.** This describes the previous Admin and Staff. The current design is in the [Admin](../../apps/admin/README.md) and [Staff](../../apps/staff/README.md) READMEs. See [archived apps](../archived-apps.md).

The shell keeps the actor, the current scope and the way back clear while a person moves from a collection to a record and completes a task. This contract governs Flutter Web. The Admin profile below is the design pack default. A product profile can replace an explicitly named layout or interaction without changing access, data ownership or the meaning of a command. Native Teacher and Guardian shells retain their own specifications.

## 1. Choose the smallest surface that completes the task

| User intent | Surface and entry | Return on success or dismissal |
| --- | --- | --- |
| Find or compare | Addressable page with one primary collection, its controls and status | Keep the committed query, order and view |
| Act on a self-contained row | Row overflow with named commands | Return focus to that row |
| Understand a record | One addressable read-only inspection, opened by a real identity link or View | Close to the owning collection, Back to the previous inspection |
| Change a bounded set of values | One labelled modal with a single save boundary | Same record and section, or the originating row |
| Review an irreversible or consequential action | Confirmation with subject, scope, consequence and explicit verb | Invoking control, nearest surviving row or heading |
| Work through steps or across a roster | Addressable task with progress, working area and persistent actions | Resume the original inspection or collection |
| Adjust one section of a singleton | Flat read-only sections, one Edit command per permitted section | Return to the section, announce its outcome |

A drawer earns its place by adding facts, relationships, history, a preview or a review. A duplicate of the row plus Edit and Delete stays a row menu. Row count alone never turns a bounded confirmation into a task. Overview, time grids, authentication and verified-identifier lookup each use their own body. They retain the same scope and recovery rules.

## 2. Frame and ownership

Resolve session, actor, permitted context and destination before mounting protected content. The route owns committed location, queries, grants, record identity and commands. The shell owns navigation, focus transfer, feedback and return context. A control owns transient hover, focus and disclosure. A resize, refresh or rebuild cannot submit a command or change scope.

The reading order is skip to main, navigation, global controls, one main landmark with one page heading, then the status region. Where global controls live inside navigation, expose them once. Give each nested collection its own heading. Keep the main heading and content on one leading edge. The window chooses the navigation mode. The actual box after navigation, padding and any split panes chooses the layout of each child.

Keep one vertical scroll owner per active region. Navigation can scroll independently while its identity and exit controls remain reachable. When remaining height cannot contain one destination, allow the navigation contents to scroll as a unit. Keep document width within the viewport. Confine horizontal overflow to an explicitly labelled comparison, schedule or tab region. A floating drawer overlays the existing page without resizing its columns.

### Admin frame

| Window in logical pixels | Navigation | Content at the boundary |
| --- | --- | --- |
| Width at least 944 | 240 grouped sidebar | 944 − 240 − 48 = 656 |
| Width 720 through 943 and height at least 800 | 64 icon rail with accessible names and tooltips | 720 − 64 − 48 = 608 |
| Width below 720, or height below 800 in the rail range | Closed navigation drawer with a visible opener | 719 − 48 = 671 |

Use 16 page insets below 600 and 24 otherwise. Cap the page at 1440, the reading measure at 800 and the ordinary editor at 512. A wider window can leave less room when navigation expands. Recalculate from local constraints at every boundary. At 943 × 900 a five-column grid can have 831 available. At 944 × 900 it has 656 and must reflow. Preserve the same query, selected section, record, draft and focus key across that change.

Use AdminNavigation and PageFinderButton with the same authorized menu. Keep Overview, Schools & Organizations, Operators, Integrations and Settings in Workspace, then Support, School Activities and Admin Activity in Operations. Keep My account, language, appearance and sign-out reachable. Expose the active route and a labelled finder on every mode. Ctrl or Command + K opens it once outside a modal or composing text. Escape returns focus. Navigate only to a permitted result.

Admin uses the operator session. A school or organization selected within a feature scopes that feature alone. Never put membership, academic year, class or term in the Admin shell. The sign-in page has no workspace navigation. A restricted operator gets Retry and Sign out. Failed sign-out reports that server logout is unconfirmed and offers retry. The X-PLATFORM-SETTINGS exception replaces collection and inspection with one policy snapshot. Settings uses Platform administration and School defaults and limits with section-level edits and required reasons. Follow the section contract for responsive tabs and accordions. Account remains its own destination.

## 3. Transitions and scope

Build navigation and lookup from effective grants. Omit unavailable destinations for missing grants, including empty groups, without hiding a permitted destination on a transient read failure. Preserve a visible explanation for an authorized command blocked by business state. Omit empty menus. Recheck direct URLs, scope changes and command submission independently. A destination change closes the navigation sheet after the guard accepts the change.

For a switchable workspace, preview and committed scope are separate. Preview loads only the candidate options. Apply validates the complete choice, runs the dirty-work guard and commits once. Keep editing retains the old workspace. Cancel restores the trigger. On commit invalidate old reads, caches, selections, counters, drafts and return paths whose scope changed. Resolve the new grants and route before revealing records. On failure explain the failed step and offer a safe retry. Never render the previous scope while the new one resolves.

Bind reads to the actor, scope, route, record, section, normalized query and a monotonically increasing request generation. Accept only matching responses. A late response from a first visit to A must fail even after A → B → A. Revoke visible protected content immediately on access loss, remove affected selections and return to the nearest permitted destination. Keep language and appearance independent of the data scope.

## 4. Collection anatomy

Order the region as title and known scope, primary controls, applied criteria, optional selection bar, result body and a live continuation or summary. Show an authoritative total only when provided. Distinguish matching, loaded and selected counts. Opening a filter never moves the results. Search applies to the declared dataset. Specify the commit policy for each query. Clear search preserves facets. Reset filters preserves search and context. A committed query change starts a new generation at the top. A failed append keeps every loaded record and offers an inline retry for that batch.

Use the directory or activity recipe. FeatureView owns the route and scroll frame. DeskPage aligns the heading and page action. Use DeskTabs or its single-open accordion, DeskToolbar, DeskSearch, Filters, Columns and the shared result surface in that order where applicable. Preserve the approved Admin search and draft filter policies. Do not add an empty Filter control. Keep the primary action visible on Admin pages when permitted.

Use DeskDataGrid on SfDataGrid and DeskCalendar on SfCalendar. Respect the table contract for the 40 header, 52 or 72 rows, 12 inset, avatar and count alignment, 128 action budget, sorting and continuous loading. Admin switches to labelled records when either width test fails or scaled 14 exceeds 16. Preserve all data and actions. Apply a profile's explicit horizontal comparison requirement before choosing this fallback. Place each comparable number under its own trailing header. Never imply full-dataset sorting for a loaded subset.

A list is a single flat surface with dividers and content-height rows. Only navigable identities have links and a directional affordance. Selection, navigation and row commands have separate hit targets, semantics and keyboard actions. Keep the open record, keyboard focus and selected IDs independent. In selection mode announce the count even at zero. Clear empties IDs while retaining the mode. Exit also restores the regular controls. Select loaded rows covers eligible loaded IDs only. Permit a matching-set operation only with authoritative support, explicit count and scope.

## 5. Inspection and return

Use one inspection at a time. For drawer inspection use half the viewport from 1024 and full width below. At 1024 a 512 drawer with two 24 insets leaves 464 for facts, so stack them. From 480 usable pixels pair facts only if the whole group fits. At 1056 the same calculation yields exactly 480. Keep long addresses and descriptions full width. Read-only facts use text. Use a disclosure for secondary technical detail. Show empty, restricted and missing fields according to their actual meaning.

Order drawer content as type and contextual Back and Close, identity with supporting context and status, up to two safe direct actions plus overflow, then ordered sections or named domain tabs. Keep chrome reachable. If the fixed region would leave less than one complete target and one line of body text, move identity, actions and section navigation into the single body scroller. Keep Close visible. A record command belongs beside identity, a related command beside its collection and a sub-record command on its row.

| Section | Required content |
| --- | --- |
| Facts | Section name, scope when needed, then labelled values. Avoid disabled fields. |
| Relationships | Scoped title and authorized count, collection controls and assigned view. Keep a real empty state when authorized. |
| Document or preview | Selectable paragraphs in reading order, accessible attachments and a readable fallback. |
| History | Events in declared chronological order with actor, localized time and outcome. Mark gaps explicitly. |
| Review | Current and proposed typed values, reason, affected records, consequences and decision status. |
| Summary | Named scope, period, units, precision and source of each figure. |

Use sections for one reading context. Independently visited domains own separate addressable sections, loading and retry. With one authorized domain hide the selector and retain the canonical location. Do not repeat the identity inside each section. An error in one domain leaves the other authorized domains usable. Preserve selectable long text, real times and actors, units, precision and the scope of summaries.

| Event | Location and return rule |
| --- | --- |
| Open A from a list | Save owning URL, query, view, section, anchor ID, within-row offset, loaded extent and focus key. Push A. |
| Open B from A | Save A and its section. Replace visible inspection with B. Push a history entry for B. |
| Back from B | Restore A and its section. Restore the related link. Never mount two drawers. |
| Close from B | Exit the chain to the original list and its anchor. Do not replay each related record. |
| Form above A | Dismissing the form restores A, its section and invoking action. |
| Enter B by direct link or reload | Resolve B with the authorized route alone. Close to B’s validated owning collection when the previous context cannot be proved. |
| Origin gone or access changed | Explain the change and choose the nearest permitted parent. Drop incompatible query state. |

Reconstruct enough authorized batches to find the saved anchor. If it disappeared, restore the nearest surviving row. Restore focus to the invoking control, nearest record or collection heading in that order. Use history traversal only for a proven return. Otherwise replace with the validated destination. Never accept an arbitrary return URL. Browser Forward can reopen an authorized review but cannot run its command.

## 6. One foreground owner

Navigation, inspection, editing and task surfaces share a dismissal policy. Close a transient menu or picker first. A foreground dialog takes precedence over inspection. A task replaces inspection visually and retains its return descriptor. A discard prompt temporarily replaces the current form’s controls, preserving its draft. Never stack two active dialogs or expose inactive controls to focus or assistive technology. Escape handles one layer per press. Lock background scrolling only while its owner is inactive.

Use a bounded editor for one save unit. Limit ordinary width to 512 and explicitly assigned wide forms to 768, with at least 16 viewport clearance. Keep header and actions visible around one scrolling body. Respect safe areas and the keyboard. At short heights reduce nonessential chrome first, then allow the title and body to scroll together while keeping the final actions reachable. Keep labels persistent and errors adjacent. Focus the first enabled field unless loading. If the heading held focus throughout loading, advance once the fields are ready.

Validate on blur, on correction of a failed value and on submit. Focus the first invalid field. Enter in an ordinary single-line editor uses the same submit path. Multiline, IME composition, open pickers and explicitly assigned data-entry keys take precedence. Keep the action label and width stable while pending.

A confirmation names the action, target or exact selection, consequence, any required reason, pending or error feedback, then Cancel and an explicit action verb. Focus Cancel or Keep editing first. Block missing prerequisites. Opening, restoring, pressing Enter in a field or dismissing must never confirm. Revalidate actor, permission, state and revision. A stale review requires a fresh decision.

| State at any exit, including browser Back | Required response |
| --- | --- |
| Clean | Leave once. Restore the correct focus and scroll owner. |
| Dirty | Defer the proposed destination. Keep editing returns to the draft. Discard executes that destination exactly once. |
| Bounded command pending | Prevent duplicate submission and dismissal. Announce progress. |
| Outcome unknown | Explain uncertainty and reconcile with an authoritative read before permitting another write. |
| Rejected | Retain values, identify the error and allow a safe correction or retry. |
| Saved, refresh failed | Mark saved fields clean, announce success and staleness, retry the read only. |
| Durable job running | Leaving stops local observation. Resume by authorized job ID. Cancellation is a separate permitted command. |

A task identifies its target, progress, work area, save unit and completion. Show partial success by record where applicable. Do not present a batch of independent commands as one atomic action. Keep secrets, documents, drafts and verification values out of URLs, history and diagnostics.

## 7. State and access checks

| Observed condition | Visible treatment |
| --- | --- |
| Initial read | Skeleton matching the assigned structure and one announced loading state. No invented total. |
| Same-scope refresh | Keep valid rows and position. Indicate refreshing without stealing focus. |
| Empty collection | Explain the scope and name a permitted first action. |
| No matches | Preserve the query and offer Clear search or Reset filters. |
| Denied | Explain access and offer an authorized return without exposing counts. |
| Missing capability or history | Show Unavailable. Offer a recheck only if meaningful. |
| Read failed | Localized explanation and Retry at the failing region. |
| Mutation failed | Retain input and show inline feedback. Distinguish rejection, partial completion and unknown outcome. |

Keep every action accessible by keyboard and touch. Use Enter on links and Space on checkboxes. Menus support Enter or Space, arrows, Home, End and Escape. Contain focus in the current modal and restore it after dismissal. Provide contextual accessible names for icons, visible focus at clipped edges and text for status. Announce changes once, without reading the whole grid. Honor reduced motion. Keep the outgoing layer mounted through exit and transfer focus once.

## 8. Acceptance

- Test direct entry, related navigation, Close, browser Back and Forward, deletion of the origin and focus after filtering. Check a changed grant while the record is open.
- Test a rapid scope round trip and an out-of-order append. A stale response must update no visible row, count, error or busy flag.
- Check 320, 390, 599, 600, 719, 720, 943, 944, 1023, 1024, 1056, 1179 and 1440. Cross 799 and 800 height in the rail range. Repeat with French, English, 200% text, short height and reduced motion.
- Measure the leading content edge through title, toolbar and results and the inset through heading, identity and count. Allow one logical pixel of rounding. Preserve focus and data when moving across a threshold.
- Try every exit from dirty, pending, rejected and saved-but-stale work. Verify one write on double activation, zero writes on dismissal and zero replays on read retry.
- Each feature declares the owner, canonical location, required scope, surface, ordered content, authorized actions, loading and recovery, save unit, return target and any named exception.
