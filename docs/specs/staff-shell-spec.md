# Staff workspace for Flutter Web

> **Archived.** This describes the previous Staff. The current design is in its [README](../../apps/staff/README.md). See [archived apps](../archived-apps.md).

This is the Staff profile of the [Flutter Web app shell](app-shell-spec.md). Use the common contract for admission, one active foreground owner, command safety, restoration and state semantics. This profile defines the school workspace structure, data scope and return paths. Use the [Admin EDAYA Design Pack](../../apps/admin/DESIGN.md), its [page recipes](../../apps/admin/design/patterns.md) and the [shared Flutter widgets](../../packages/edaya_web_design/lib/edaya.dart) for all presentation. The source shell walkthrough illustrates information architecture only. Its scope is school staff. Teachers, guardians and students are managed people here. Their portal sessions never admit someone to Staff. Platform administration has a different session and navigation tree.

The [Staff architecture specification](../../apps/staff/spec.md) defines the Flutter folder structure, Levit scopes and controller ownership.

The Staff feature contract owns domain content, permissions, validation, transactions and named exceptions. A new surface cannot expand a grant, infer a missing capability, change a calculation or create a new API. Use the published Staff route catalog and query codecs for public addresses. Existing links must keep working.

## 1. Window, navigation and context

Use Desk.navigation for the sidebar, rail and drawer. Allow a user to collapse the wide sidebar to the rail. Save this preference per account. In narrow windows the navigation drawer leaves visible clearance and has a close control. Keep the header and school selector aligned. Place the localized main title in the app bar. Use DeskPage for the content inset and any distinct task or record heading. Use the pack’s type, spacing, focus, light and dark themes, targets and status roles. Keep appearance preferences independent of the platform account.

The navigation body has its own vertical scroll owner. Keep the current destination visible. In collapsed mode reveal names on keyboard focus and pointer hover. Opening a group by keyboard or activation reveals the expanded navigation over the page without moving the content edge. Keep it open while focus or the school picker is inside. Escape closes the top owner. Never require hover. Mobile navigation traps focus, slides from the left, and dismisses on accepted navigation, Escape, outside activation or its Close button. Restore the opener when dismissed. The mobile sheet never writes the desktop pin preference. Crossing a navigation breakpoint releases obsolete focus traps and restores the same destination in the new mode.

Only show account name and role when the header has at least 768 usable width and both fit. Preserve the accessible account name and avatar when the text disappears. At very narrow widths remove decorative detail before labels. Offer named English and French options next to appearance and account. A locale change preserves committed route, draft values and focus.

### Menu search and folding

Keep Dashboard as a direct link. Each other nonempty section starts open and folds independently. Save folded section names per account in the current browser. Retain those folds across reloads, changes of year and language, and navigation. If the current page belongs to a folded section, show its name once beneath the section title. Fold the class selector with Classes. Keep all permitted shortcuts available on the icon rail.

Place search below the school selector. The rail search button opens the expanded drawer over the page and focuses search without changing the pin. Ctrl+K or ⌘K does the same from the workspace. The ordinary mobile menu opener leaves the keyboard closed. Match words against the current language’s section and destination names, ignoring case and French accents. Show matching links under static headings, including matches inside folded sections. Hide empty sections. Keep counts with their links. Show a localized empty result with a working clear action.

Enter opens a single match. Clear or Escape restores the prior folds and scroll position. Escape from an empty search in a drawer closes the drawer. Recheck access and class context on selection. Keep menu input out of page filters, URLs, persistence and network requests.

### Destinations

Order is Dashboard, Inbox, School, Classes, Finance, Configuration. Show only authorized children. Omit an empty group. Keep an authorized location visible during read failure. Persist no counts across context changes. Each count belongs to its own queue. Never combine recipient deliveries, conversations and corrections into one badge.

| Inbox entry in order | French | Path and scope |
| --- | --- | --- |
| My inbox | Ma boîte de réception | /account/inbox for the signed-in account and recipient profile |
| School messages | Messages de l’école | /school/messages for conversations and separately authorized teacher oversight |
| Corrections | Corrections | /school/corrections with its own workflow grants |

Inbox is their only navigation group. Omit Activity log until a public Rust operation, page and school grant exist. Class selection belongs to Classes. Place a term beside its affected academic content with dates on every option. A term is independent of collection filters.

### School preferences and ownership

Place **School preferences** / **Préférences de l’école** immediately after School profile in Settings / Configuration. At `/configuration/school-preferences`, staff with school-wide access management can edit automatic account invitations and teacher quick codes, inspect the portrait size limit and review notification channels. Only the owner can change channel defaults.

In the account menu, place **School ownership** / **Propriété de l’école** between Account security and Support for the selected school's owner. Open `/account/school-ownership` inside the school workspace with a return to the caller. Require a current owner grant and verify ownership for that school before reading transfers or offering invitation, resend or revoke actions. Keep the three personal account tabs unchanged.

Support opens `/support` for the selected school and retains its school picker. Redirect old `/school/administration` links to School preferences, `tab=ownership` to School ownership and `tab=support` to Support. Keep the support case and offset, using the active school even if the old link supplied another school.

### School and academic year

The entire sidebar identity band is one button. Use the 32 px symbol beside the school name and muted year, a downward chevron at the upper right and a 26 px symbol in collapsed mode. Preserve full names in the accessible label and tooltips even when values truncate. The trigger works expanded, collapsed and inside the mobile sheet. Show the committed school and academic year there. The picker is a single bounded dialog. The mobile sheet remains mounted and inactive beneath it. Dismissal restores its trigger in the still-open sheet.

1. Copy the committed pair into a preview. List authorized schools. With one membership use a read-only school name. Fetch only the preview school’s years, newest first. Show dates and Draft, Published or Archived status. Preserve an explicit valid current year. Require a choice when there are multiple alternatives and no valid current year.
2. Clear obsolete options immediately when the preview school changes. While loading or after failure disable Apply. Offer Retry for that preview only. A successful empty catalog allows applying the school without a year. Distinguish this from a denied or failed read.
3. Apply guards existing dirty work before commit. Keep editing preserves both preview and underlying draft. Cancel, Close, outside activation and Escape discard the preview only. Revalidate membership and the school/year pair before committing them together. A rejected choice leaves the old committed pair intact.
4. On success invalidate old generations, grants, selections, drafts, counters, case-specific return metadata and data caches for the changed scope. Resolve new access before mounting protected content. Re-evaluate class and local term. Never display stale roster, finance or academic data. Keep school-only destinations usable when there is no year. State what is missing in a year-dependent view.
5. Keep each preview request independent from the committed data generation. A late preview or previous workspace response cannot change the active choice, errors, progress, counts or records.

## 2. Collections

Follow the [Staff collection header](../../apps/admin/design/contracts.md#staff-collection-headers). The shell displays the localized page title once. Each collection uses DeskCollectionToolbar, including related lists on tabs and record pages. Use the compact theme. Allow controls to wrap using local width and text scale.

Search the authorized matching dataset. Debounce typing by 250 ms, flush Enter and clear immediately and cancel obsolete searches. Live search has no submit button. Follow search with at most one select, toggle or Filter button. Students puts status, class when available and pending portraits at school scope in one popup. School message order is a domain filter. Count applied non-default criteria, excluding search, sort and context. Icon reset preserves search and context. Escape dismisses the topmost popup without undoing applied changes.

Show one live insight such as the matching count or loaded of total. Follow it with at most one authorized primary action, then a three-dot menu for remaining page and collection commands. Keep a blocked primary action visible with its reason. Keep filters outside the menu. Omit empty menus. Put record commands in the identity header, related commands in the related collection and sub-record commands on that row. A row shortcut must match the full command’s grant, label, scope and result.

### List, table and selection

List and Table are the entity views. School Students, Class Students and Activities offer both, default Table. Others follow the assigned view. All three Inbox queues remain tables. Preserve query, selection, order and equivalent actions on explicit view change. Use DeskDataGrid with DeskGridLayout, DeskGridCell and optional DeskField.actions. Use one authorized field definition for header, cell, sort, visibility and export. Identity remains mandatory. Respect the column average and the sum of the individual minima. Use labelled records when either check fails or text scales past the pack limit. Preserve the chosen URL view across responsive changes, the same commands and the authorized facts. Keep the grid flat and do not wrap it in a second panel. Use full-query sorting wherever supported by Rust.

Keep Columns independent of Filters. Preserve authorized visibility choices. Reserve space for permitted actions and provide keyboard access to inspection. Omit a menu when it has no available commands.

Selection mode replaces utility controls with checkboxes without shifting columns. The header selects eligible loaded IDs, shows unchecked, mixed or checked state and disables when none qualify. The selection bar appears immediately above results even at zero and shows eligible actions, Clear selection and Exit selection. Distinguish Export matching and Export selected. Preserve selection through inspection, sorting and view changes. Clear on scope, search or facet changes. Prune newly ineligible IDs immediately.

Use the pack’s hover tint. Open record adds a 2 inset leading marker and an accessible current identity. Bulk selection uses information tint and a checkbox, taking precedence over hover. A selected open row retains the marker. Keyboard focus draws a separate inset ring. No state moves columns. Append automatically near the end with one in-flight continuation per query. Deduplicate by stable identity. Halt non-advancing continuations. Preserve loaded rows on failure and retry that continuation only.

## 3. Inspection, account and editing

Use one right-hand inspection region at half the window from 1024. Below that width replace only the page body. Keep the shell visible. Do not open full-screen popups. Keep contextual Back and Close reachable above the scroller. Use Desk.motion for custom animations and respect reduced motion. Follow the [facts and preferences](../../apps/admin/design/contracts.md#facts-and-preferences) group rule. Stack below 480 or if any label and value pair cannot fit. Render read-only facts as labelled, selectable text. Reserve inputs for actual editors. Present each identity, fact and status once within the active scope, including a single explanation of absent values.

Keep one inspection. Related links replace the visible record. Contextual Back restores the previous record, tab and focused link. Close returns directly to the original list with its anchor. Direct entry without valid origin returns to the target’s own collection. Resolve identity independently from loaded rows. Hide unauthorized domains. Keep one available domain addressable without a strip. Multiple independent domains use square underlined route links with accessible horizontal movement. Preserve true unavailability and independent retry. Ordinary bounded mutations never appear inline in inspection.

### Navigation feedback and return paths

Use StaffLayers for an inspection above its live collection. Keep the source row selected and preserve filters, loaded pages and scroll position. In a wide window dim the covered work area with the theme scrim at 32% and slide the inspection in from the right. Below 1024 keep the shell in place and use a short body transition. Keep the same record header through a tab change. Search, filters, rows, redirects and ordinary tab changes do not replay the entrance.

Use StaffDialog above the calling record, list or tab for an editor or confirmation. Cover the inactive shell with a 36% scrim and use one focus scope for the foreground. Retain existing discard and busy checks for all dismissal paths. Keep native dialogs and menus on their own transition. Use StaffScrollPage for a pinned heading and one scrolling body. Keep long actions reachable with the keyboard visible or text enlarged. Import and timetable generation share an inset assistant with a 900 px width limit and 32 px clearance from 1024, otherwise 16 px. Bulk attendance, grade entry, finance checks and assignment management retain the full work area and a visible return.

Use Desk.standard for the opening fade with a slide or a centered scale from 0.97. Use Desk.quick for body changes and the return to the caller. Desk.motion removes travel and delay when motion is disabled. The barrier, focus boundary, current record and visible exit remain. Access loss and changes of workspace take effect immediately.

Cancel dismisses the current edit. Back returns to the previous authorized record or task. Close on a record returns to the originating collection. Escape acts on the topmost surface. Consume an existing matching history entry from the same workspace where possible. Replace a direct link with the feature’s validated fallback. Never infer a return by counting a fixed number of browser steps. Keep caller references local to the current session and out of query parameters.

### Worked example — Students

Use /school/students with q, class, status, photoReview, sort, sortDir and supported view. Show published portrait and name, school and global identifiers, current class and enrollment state. Optional data depends on authorization. Never request or display protected health information as a default enrichment. Follow the feature’s distinct read and edit grants.

- Open /school/students/{id}/profile. The header identifies the student, identifiers, class, year and status. A pending portrait proposal has its own review section. Authorized replacement starts on the avatar. Keep Personal details, protected Emergency information and relationships in their assigned order.
- Preserve Profile, Enrollment, Attendance, Grades, Report card, Incidents, Finance and Documents in that order when authorized. Enrollment uses /enrollments. Resolve legacy schooling routes there with their valid query. A domain is directly loadable and has its own state.
- Report card keeps the period or annual picker and actions, Overall result, Rank and dated Status, then captured modules, subjects and comments. Reflow the summaries as a group. Keep reportPeriod, annualTarget and reportVersion scoped to that result. Never substitute a draft for a published result.
- A guardian link opens /school/guardians/{id} as one reading context. Back restores the student’s Profile. Close from that guardian returns directly to the original student results. Reloading a guardian with no valid origin returns to Guardians. Editing a student profile uses modal=edit-profile on the authorized student address. Dismissing the editor restores Profile.
- Starting from Dashboard, open Students, filter the list, inspect a student and edit the profile. Cancel restores that student. Close returns to the same filtered list. Browser Back now returns to Dashboard. Browser Forward returns to the filtered list. Repeat from a class roster and follow a guardian link before closing.

### My account

Open one dialog with modal=account-profile and modalTab=profile, notifications or security. Profile is the default. Retain existing entry aliases and permit Security without a selected school. At 768 and above limit width to 832 and viewport minus 48, and height to the smaller of 640 and 80% of visible height. Below 768 keep at least 16 clearance on every edge. Pin My account / Mon compte, one Close and the horizontal tab strip above a single scrolling body. Use tab semantics and arrows, Home and End, then focus the activated panel heading. No side rail, global footer, inbox shortcut or global save.

- Profile shows photo, name, role and department. Preserve photo eligibility and immediate save.
- Notifications keeps personal destinations and optional phone. Dirty fields alone reveal local Save changes and Discard changes. Keep guardian preferences separate.
- Security loads on entry. Show methods, recovery eligibility, authenticator and a separate Current session with quiet Sign out. Launch verification explicitly. A failed read offers Retry. Require recent identity only when requested. Disable removal of the last recovery method with a reason. Confirm other removals with their session consequence. Never replay removal after verification. Keep recovery codes transient.
- Section changes, Back, dismissal, scope switches and sign-out guard unsaved or unfinished verification work. A failed section never traps someone in that section.

### Boundaries for forms and tasks

Use the common confirmation and dirty-dismissal rules. Use 16 viewport clearance, 48 minimum fields with Desk.controlRadius, persistent labels, explicit Optional text and help before errors. Pin header and final actions around one scrolling body. Ordinary forms are 512 maximum. Reserve 768 for profile, permission impact review, incident resolution, subject or chapter configuration and report-model structure. Keep Cancel before a specific submit verb. No editable reason, typed-name test or extra confirmation unless the domain requires it.

Import and timetable generation use a URL-addressable inset assistant over an inert workspace. Use width at most 900, gutters 32 from 1024 and 16 below, height equal to remaining visible viewport, 12 corners and persistent header and footer. Keep simple forms within 560. Import steps wrap horizontally. Timetable setup uses underlined tabs, a 200 class column from 768 working width and stacking below. Below 768 working width or 700 viewport height move setup dates and tabs into the body scroller. Use a 320 selection calendar viewport. Closing import stops polling only. Reopen by batch ID. Preserve timetable generation’s atomic selected-class boundary.

Multi-student grade entry and class/session attendance entry use a dedicated route in the workspace with an explicit return path. Preserve per-record versus batch outcomes and publication protections. A single mark, single attendance change, relationship picker or reason remains bounded. Keep grading’s Enter and Shift+Enter behavior. A bulk confirmation remains a confirmation.

### Subjects and modules

Grade-level Subjects owns grouping and subject configuration. Put module actions in the header and open a bounded URL-backed form. A module has no separate inspection. Keep the category facet independent. Subject inspection retains its drawer. Report review and publication keep their own workflow.

## 4. Location and state ownership

Path owns collection, identity and named inspection domain. Adopt the existing typed query schema for each route. Push opens, independent domain changes and substantive steps. Replace search typing, immediate facets and canonical corrections. Preserve valid underlying keys while opening a form. Query and actor state are validated before resolving targets. Never persist a secret, draft field, selected ID set or arbitrary return destination in the URL.

| Owner | Public state and lifetime |
| --- | --- |
| Collection | Authorized filters, sort and supported view. Keep loaded extent, selected IDs, scroll and focus transient and scoped. |
| Form | modal, modalTarget, modalStep and modalTab. Preserve feature-owned unlink and action confirmation selectors. |
| Task | task, taskTarget, taskStep and taskPanel. Reconcile durable work independently of a remembered click. |
| Feature | correction, gradeLevel, levelQ, year, date and rosterAt only on their owning routes. School-local dates remain civil dates. |
| Return context | Validated local origin chain with query, record, section, loaded extent, anchor, offset and focus key. No dependency on an in-memory record for deep links. |

Associate every read and command with actor, scope and generation. Never mark a failed load fresh. Distinguish a missing required field, a value not provided, an unconfigured feature, a restriction and an unavailable historical snapshot. Retain the current scope on read failure. Mutations recheck versions, update dependent data on success and roll back any permitted optimistic changes on rejection. A successful write followed by a failed read remains saved. An unknown write outcome requires reconciliation. Provide one localized announcement and a safe next action.

## 5. Named exceptions

Each row replaces only the named part. Keep the other permissions, validation, state, focus and return rules. Any new exception must identify the replaced rule, observable reason, scope and test.

| ID | Replacement and invariant |
| --- | --- |
| X-DASHBOARD | Scoped summaries and queues without a page-wide collection toolbar. |
| X-CALENDAR | School calendar groups event cards by start month so staff can read the full year and both ends of a break. The class timetable uses DeskCalendar in Week with date navigation and occurrence commands. Both keep the collection toolbar. See [Staff calendar layouts](../../apps/admin/design/calendar.md#staff-calendar-layouts) and the [browser journey](../../apps/staff/tool/live/calendars.mjs). |
| X-PERIOD-GRID | Recurring weekly slots allow move, resize, creation on empty ranges and in-slot edit or delete. Provide a keyboard form alternative. |
| X-ACADEMIC | Ordered years and scales use disclosures with nested periods or intervals and scoped menus. |
| X-CONFIG-RAIL | Levels and Classes and Other configurations use a 272 selection rail from 1024 and a compact selector below. This is structural navigation. |
| X-SCHOOL-SETTINGS | School profile uses ordered singleton sections and scoped editing. Each asset slot saves independently. |
| X-ACCOUNT | The three-panel account dialog above, with dedicated authentication, recovery and onboarding flows. |
| X-TOOLS | Tools, teacher assignments and finance checks use named task entries, previews and results. |
| X-TEACHER-AGENDA | Fixed teacher context and date controls over one bounded session scroller. |
| X-REVIEW-DECISION | Named approval, validation, takeover, resolution and read commands may execute directly when permitted. Reasons, rejection and changed data require forms. Corrections keeps Next pending within the same queue. |
| X-PERMISSION-ORDER | Only Staff Permissions binding Move up and Move down may reorder immediately. Disable boundaries, report pending or error and resolve again. |
| X-GRADE-LOOKUP | A labelled grade-scale sample returns the matched mention or code without saving. |
| X-DATE-COLLECTION | Daily attendance dates use date-range and status facets without free-text search. |
| X-SCHOOL-YEAR-SWITCHER | Use the two-phase picker in section 1 across all navigation modes. |
| X-LANGUAGE-SWITCHER | Use named language choices and keyboard dismissal. |
| X-DESIGN-SPECIMEN | Development-only /__design may show concurrent examples without production navigation or commands. |

X-PLATFORM-SETTINGS belongs exclusively to Admin. It never enables platform settings in a school workspace.

## 6. Observable checks

- At 719 open navigation and preview a different school. Escape returns focus to the identity inside the still-open sheet. A second Escape closes navigation. At 944 restore the prior desktop pin preference.
- Select two preview schools rapidly. Return the first response last. Only the second catalog can enable Apply. Try an empty catalog, denied membership, missing term and dirty rejection.
- Enter selection, select a loaded subset, open a student, follow a guardian, go Back and Close. Check original query, view, anchor, focus and selected IDs. Compare direct entry and revoked access. Verify that editing or opening a menu never selects a row.
- Check 320, 390, 719, 720, 768, 943, 944, 951, 1023, 1024, 1179 and 1440, plus 200% text and short height. Use French and English, keyboard-only traversal, reduced motion, long names and missing values. Keep the inspection command reachable in both tables and compact records.
- Open a form by URL, restore it, press Escape and use browser history. Verify zero writes without explicit submission. Simulate conflict, loss of access, unknown outcome and saved-but-stale recovery. Check return after a partial entry task and after a durable job is reopened.
