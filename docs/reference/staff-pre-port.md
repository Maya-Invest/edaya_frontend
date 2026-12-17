# Staff Flutter pre-port review

**Ready for an isolated port. Keep Svelte in service.** On 15 December 2026 the source was frontend `1b96db6`, mobile `f71b43f` with pending Admin and shell changes, and Rust `9c376e0`. The Flutter target is a separate school web app. Admin is an operator client. Guardian and Teacher are native clients. None supplies a Staff session.

## Evidence and limits

From the mobile root run `python3 apps/staff/tool/review.py` with both sibling checkouts. The [source](../../../edaya_frontend/apps/webapp/src/routes/) has 103 page components, 33 page loaders and 131 distinct page directories. Five directories have both. The [page-by-page map](staff-source-map.md) links all of them, likely UI issues, and local Rust references. Empty pages often delegate to the enclosing layout. The scan found Dart methods for 184 distinct directly invoked query and command names present in [Rust OpenAPI](../../../edaya_backend_rust/contracts/openapi.json). An additional 28 method names follow the same call syntax but are outside that count. They include feature helpers and need to be traced through their adapters. Both generated clients and the disposable Rust Worker report fingerprint `428f380c6191a93f0fa53c24f6bb64a735ac359cba4d5995fbf6bd63dd12cea4`. The SDK is Flutter 3.44.9 with Dart 3.12.2 and Levit 0.2.0. Shared brand assets, fonts, browser cookie transport and generated school client are present.

This is a source inventory and a binding-name check. It does not qualify rendered pages, computed calls, custom uploads, binary downloads, command bodies, grants or the semantics of a successful response. Those require individual journeys. No production accounts, deployments or writes are needed to start. The existing mobile release pipeline has no Staff target. Validate hosting, path rewrites, permitted browser origins and the Syncfusion distribution licence before release.

### Presentation and state

Use the [Admin EDAYA Design Pack](../../apps/admin/DESIGN.md) for both web apps. Its [Dart package](../../packages/edaya_web_design/lib/edaya.dart) owns the appearance, column budgets and controls. Staff’s shell walkthrough is a reference for information architecture, navigation and return paths. Staff owns its school and year selector, queries, permissions and command behavior. Keep state and logic in the Levit scope for the active session, query, record or draft.

### Differences that affect the port

* Drop the TypeScript API switch and reject legacy issuer `b=0` before sending an invitation secret. Browser session cookies belong to Auth. Business requests carry a resource token and frozen school, actor and year headers. Never substitute a platform or portal profile.
* [DashboardSummaryHeader](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/dashboard/components/DashboardSummaryHeader.svelte) repeats the sidebar's school and year and the account identity. Keep those in the shell and the period and snapshot time on Dashboard. Show each figure once per scope. Preserve distinct measurements, units, official and proposed values.
* [PersonProfileFields](../../../edaya_frontend/apps/webapp/src/lib/components/school/shared/PersonProfileFields.svelte) line 47 uses an input for the immutable identifier. Use labelled selectable text with the separate authorized correction command. Apply this to locked grade-scale bounds, reviewed [attendance decisions](../../../edaya_frontend/apps/webapp/src/lib/smart-components/attendance-review/AttendanceReview.svelte) and published or unauthorized report comments. Preserve temporary pending locks on real editors.
* Replace the viewport-sized account dialog and compact inspection overlay with inset content or an addressable reading page. Daily attendance, lesson roll call and multi-pupil grading use task pages with their own Back and save boundaries. Preserve the inset import and generation assistants. Never stack dialogs.
* Activity log (§7.38) has no page or public school audit operation here. Keep it absent. The notification delivery log is separate. Structure Details report-card links currently redirect to Subjects. Calendar currently groups by month. Reconcile the calendar grid and model addresses with the feature owner before replacing either flow. Keep the current source behavior meanwhile.

## Page review register

Paths below group pages that share a layout. The child names identify separate inspections or tabs. These are port decisions, not completion claims. The [route inventory and feature contracts](../../../edaya_frontend/docs/specs/feature-architecture-spec.md), [navigation grants](../../../edaya_frontend/apps/webapp/src/lib/navigation/nav-catalog.ts) and [URL contract](../../../edaya_frontend/docs/specs/route-state-spec.md) supply the full decision tables. For every row use one heading per scope, plain facts, a bounded editor per save and an explicit confirmation for consequential commands.

| Source family and children | Required content and checks before switching ownership |
|---|---|
| /, login, login/demo | Restore once. Show one contact step, terms, OTP, enrollment, recovery and eligible registration. Demo only prefills a development form. |
| invite, invite/role/token, account_linking/role/token | Route the original claim to its issuer, mask contact, require explicit acceptance and independently retry bootstrap. |
| onboarding | School, Structure, Staff, Review. Show dataset labels as text. Keep the same provisioning attempt after interruption. |
| support, school/administration | Separate account help from school access control. Check owner and support grants before every action. |
| account/security, account/notifications, profile query | One account header. Keep verification transient, section saves independent and Security available without a school. |
| dashboard | Use the selected period, server counts, actions, events and class risks. Omit repeated KPI values. Distinguish null from zero. |
| account/inbox, school/messages, school/corrections, school/marks-review | Keep the three queues, counts and read authorities separate. Show message body once. Keep review reasons, prior values and the grades redirect. |
| school/students and classes/classId/students | Server query, facets, matching total, selected IDs and view. Preserve class scope independently. Check replacement drawer navigation to Guardians and return. |
| Both student profile and enrollments | Header owns identifiers and status. Personal facts, protected health, relationships and notes have separate grants. Preserve placement history, subject choices and legacy schooling links. |
| Both student attendance, grades, report-card | Keep dated attendance, recorded marks and published snapshots independent. Use text for closed decisions and published comments. Keep annual/period and version keys. |
| Both student incidents, finances, documents | Separate involvement, transactions and issued documents. Never infer a zero balance, permission or available download. |
| school/guardians and record | Contact facts once, linked pupils, guardian priorities and invitation status. Relationship editing has its own command. |
| school/staff, profile, permissions | Separate descriptive role from effective grants. Keep preview independent of live bindings. Preserve reorder eligibility and partial creation recovery. |
| school/teachers, profile, assignments, availability | Keep descriptive identity once. Scope appointment, unavailable intervals and correction forms to the record and year. |
| Teacher timetable, evaluations, family-feedback, documents | One agenda scroller, period picker scoped to results, published feedback thresholds and issuance status. |
| school/calendar, announcements, events | Preserve date spans, event location and authorized actions. Separate announcement audience from body. Keep incident takeover, participants, measures and reasons. |
| school/family-feedback, setup, audience, moderation, results | Preserve audience snapshots and suppression. Separate draft questions from moderated results. |
| classes/classId/timetable, details, attendance, logbook | Preserve occurrence identity, lesson-only logbook, collision checks and revision. Roll call is a route. A single correction is bounded. |
| Class teaching, students, progression, logbook | Show subject once. Keep participation, progress and dated entries independently scoped and retryable. |
| Class evaluations, details, grading | Preserve keyboard movement, draft versus official values, corrections and batch outcomes. Navigate to the entry task. |
| Class report-cards and result | Show result once per version. Keep generation, review, publication and export separate with their original revision checks. |
| Class attendance and day | Keep date and status facets. Merge existing drafts and retry only failed changes. Enter the roster by route. |
| finance/fees and fee, billing, overview, payments, history, payment | Preserve currency and exact amounts. Separate obligations, allocations and receipts. Reconcile stale invoices and uncertain outcomes before retry. |
| configuration/school, academic, period-grid | Use labelled school facts with independent asset slots. Distinguish calendar periods from repeating weekly slots. Keep keyboard alternative and rollback. |
| Structure details, classes, profile, assignments | Keep level selection in the route. Distinguish level policy, class information and assignment permissions. |
| Structure subjects, progression, logbook | Keep modules with subjects. Do not duplicate class progress editors in configuration. Preserve existing child addresses. |
| Grade scales, family-feedback-templates, permission-profiles | Use text for derived bounds. Keep grading lookup unsaved. Preserve template revisions and binding impact previews. |
| Notifications and template, notification-log and delivery | Separate policy from masked delivery history. Never turn accepted into delivered. No replay on inspection. |
| Other, academic-disciplines, discipline, placement-statuses, staff-roles, subject-categories | Resolve first permitted child. Simple reference records use row actions. Keep each catalog's dependencies and delete rules. |
| Tools, finance-checks, teacher-assignments | Keep imports resumable by batch, timetable atomic by selected classes, reconciliation readouts separate and assignment changes explicit. |
| Root loaders, role and staffing aliases, old homework, subjects, level, report and reconciliation paths | Canonicalize once, preserve valid filters and IDs, recheck access, never execute a command on entry. |
| __design | Development only. Exclude fixture data, sample actions and authentication shortcuts from release. |

Use the [per-route acceptance matrix](staff-flutter-migration.md#per-route-acceptance) for both locales, narrow widths, large text and keyboard return. Record actual results separately from the register. A missing command or unsupported deep link keeps a family on the existing client.

## Flutter pilot review

The [running example](../../apps/staff/README.md) follows the Admin sign-in, overview, directory and inspection recipes. The audience is school staff. The task is to locate a pupil in the current school and year, check an authorized guardian and return to the matching results.

| Route | Data and access reviewed | Remaining scope |
|---|---|---|
| Login and shell | Cookie session, Staff membership, academic context, effective actor and school grants. Guarded test codes only on the test build. | Invitation routing, onboarding, security and switching during a dirty edit. |
| Dashboard | School overview, local academic period, timestamp, KPI rows, events, finance and class risk. Unavailable is distinct from zero. | Destination-specific actions outside the pilot and complete domain checks. |
| Students | STUDENT_READ, getStudentDirectory, getStudentProfile and optional class labels. PARENT_READ controls related contacts. | Profile domains, restricted health, pictures, enrollment, editing, column selection and bulk operations. |
| Guardians | PARENT_READ, getGuardianDirectory and getGuardianProfile. Contextual inspection returns to the student results. | Linked pupil history, relationship commands and invitations. |
| Staff and Teachers | STAFF_READ, separate staff and teacher directory queries and profile reads. Role text has no authority over grants. | Permissions, appointments, timetable, assignments, documents and writes. |

### Impeccable and Emil design review

Compared the actual Flutter results with Admin Schools and its grid budget. Check the generated synthetic captures under `.ci-evidence/staff/`. The browser test waits for Flutter to render. A static scan of HTML alone cannot verify a CanvasKit application.

| Before | After | Why |
|---|---|---|
| The school summary repeated account, school and year. | The shell owns identity and the overview owns period and figures. | Each value has one scope. |
| Read-only details looked editable and appeared as disabled textboxes. | One selection area with ordinary labelled facts and a grouped missing-value note. | Readers can copy facts and distinguish editable fields. |
| A fixed-width table overflowed at compact sizes. | DeskGridLayout selects labelled records when the column minima or text scale fail. | Record identity and inspection stay reachable. |
| The source expanded overlays to the viewport. | The profile replaces only the working region on a small screen. The school picker stays inset. | Keep one foreground task and a visible return control. |
| The profile could leave focus on a grid cell. | Focus moves to Close when the profile opens. | Escape reaches the active task without requiring a pointer. |
| The filter popup could remain above related profiles. | The menu owns focus when open and closes before inspection. | Escape closes the right surface. |
| A long staff role broke mid-word as a raw API key. | Translate the role using the source catalog and use the pack’s detailed rows. | Staff can read a role without interpreting a database key. |

### Verification scope

- The local Rust demo browser journey covers OTP, opening and canceling the school and year picker, summary rendering, all four directories and inspection, class labels arriving after the roster, search, dismissal, Back, Close, French, theme switching and compact layouts. Screenshots are synthetic. The journey switches from Cocody to Central, verifies the empty directory and absence of the prior pupil, then returns to the original roster.
- The Flutter tests exercise 11 window widths between 320 and 1440, including 200% text at 320 and 951, and check denial, stale reads and a year removed between preview and Apply. The test fixtures are deliberately distinct from the browser dataset.
- Admin’s Levit MCP audit exercises the shared presentation code in the platform client. Its leak counts apply to Admin. The Staff inspection target has separate loopback guards. The static detector is supplemental. Its warnings were confined to Admin’s existing HTML handbook. Actual Flutter behavior was checked with the browser and widget journeys.

The inventory and pilot do not establish cutover readiness. Still required for release are domain-specific mutation journeys, real screen-reader checks, supported browser coverage, authoritative role-range testing and sign-off on all remaining page families.
