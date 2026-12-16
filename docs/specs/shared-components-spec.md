# EDAYA mobile component registry — 1.0.0

Normative for the current Guardian and Teacher apps. Extend these components before adding new shared UI. Controllers, calculations, routing and callback conditions remain unchanged by visual work.

| Component | Source | Reuse contract |
|---|---|---|
| AppTheme / EdayaColors / EdayaTypography | shared `lib/src/app/` | Light/dark/system entry points, generated tokens and bundled fonts. AppTheme paints the canvas inside full-page transitions, including Home to Calendar in both apps. |
| EdayaBrandLogo | shared `lib/src/ui/` | Supplied color/white horizontal, vertical, symbol artwork; minimum size and clear space; artwork width remains bounded in stretched layouts |
| Shared web entry | [Role links and recovery](../../apps/entry/web/index.html) | Use the supplied wordmark and bundled fonts. Resolve each link from its fixed role and the build environment. |
| Admin Web presentation imports | shared `lib/design.dart` | Exposes the theme, tokens, logo and data state without importing native school plugins. Current examples are `apps/admin/lib/app/admin_app.dart` and `features/login/login.dart`. |
| EDAYA Design Pack | [Web library](../../packages/edaya_web_design/lib/edaya.dart) and [usage](../../apps/admin/design/README.md) | Desk owns rhythm, breakpoints and density. edayaWebTheme and DeskColors own type and accessible ink pairs. Keep routes, grants, backend records and translations outside the library. |
| DeskPage, DeskGroup, DeskPanel | [Web components](../../packages/edaya_web_design/lib/components.dart) | Use one frame in FeatureView. Wrap related controls. Group independent settings in a panel. Preserve a shared left edge on narrow pages. |
| DeskSearch, DeskSearchField, DeskTabs, DeskToolbar, DeskDisclosure | [Web components](../../packages/edaya_web_design/lib/components.dart) | Keep submitted query, selected tab and effective scope in the caller. The [list filter contract](../../apps/admin/design/contracts.md#list-filters) calls for a single popup for secondary filters. Keep primary search and the grid column chooser separate. When tabs cannot fit, preserve the active destination in a [single-open accordion](../../apps/admin/design/contracts.md#responsive-sections). |
| DeskMenuSearch, DeskMenuHeading | [Web navigation](../../packages/edaya_web_design/lib/navigation.dart) | The [Staff menu](../../apps/staff/lib/app_shell/widgets/navigation.dart) passes local search input, focus, section expansion and callbacks. Show expanded semantics on each toggle. Use static headings during filtering. Keep authorization and saved folds in the app. |
| DeskEmpty, DeskStatus | [Web components](../../packages/edaya_web_design/lib/components.dart) | Pass accessible copy, authorized recovery and a feature-selected tone. See the Admin list widgets. |
| Flutter Web shell contracts | [App shell](app-shell-spec.md) and [Staff profile](staff-shell-spec.md) | Choose the product profile before composing navigation, collections, inspection and editing. Keep route and grant owners outside presentation. Staff reuses the Admin pack with independent Levit scopes and Rust school grants. |
| AppShellPage and SchoolPicker | [Staff shell](../../apps/staff/lib/app_shell/app_shell_page.dart) | Keep school and year together. Preview the pair in one bounded dialog. |
| StaffLayers, StaffReveal, StaffDialog and StaffScrollPage | [Staff navigation](../../apps/staff/lib/common/widgets/staff_layers.dart) and [worked example](staff-shell-spec.md#worked-example--students) | Preserve the calling surface behind a responsive inspection or a bounded modal. Keep the active exit reachable and respect reduced motion. Use [StaffNavigation](../../apps/staff/lib/router/staff_navigation.dart) for depth and same-workspace history. |
| DirectoryGrid and ProfilePanel | [Staff directory](../../apps/staff/lib/common/directory/directory_page.dart) | Use the Admin pack’s column budget and compact records. DeskSearchField borrows the directory controller’s editing field and forwards typing to its Levit debounce. Enter submits immediately. Replace related profiles in one region. Show facts as selectable text. |
| LoginSession and PasswordlessLoginForm | [Passwordless API](../../packages/edaya_shared/lib/passwordless.dart) | Pass the caller’s session, require its own admission checks and keep device registration with native apps. |
| AdminNavigation and PageFinderButton | Admin `lib/app/navigation.dart` | Derive destinations from the same menu and operator grants. Keep links, keyboard access and the active destination available in the sidebar, icon rail and drawer. Use tooltips on the icon rail and keep the page finder available at every width. |
| Admin overview | Admin `lib/features/overview/overview.dart` | Group locale-aware counts by reporting period. The attention list links to filtered routes and the delivery period changes only the notification data. |
| Campus | [Campus](../../packages/edaya_web_design/lib/campus.dart) | Pass the product label. Decorative artwork uses the EDAYA tokens and supplied logo. Keep the illustration independent of the sign-in fields and exclude decorative geometry from semantics. |
| Admin Web lists and editors | `apps/admin/lib/app/feature_view.dart`, `shared/editors/editor.dart` | Keep selection and filters in the URL. The feature owns the [infinite loading](../../apps/admin/design/contracts.md#infinite-loading) continuation, retry and scroll anchor. Use labelled compact records, localized actions, keyboard navigation and revision-aware submissions. Use recordFact for inspection at the local 480 breakpoint. Decide stacking for the entire group. Follow the [editor contract](../../apps/admin/design/contracts.md#fields-and-validation) for 48 px fields and pinned dialog actions. These components stay local to Admin. |
| DeskCalendar, DeskEvent and DeskCalendarMove | [Web calendar](../../packages/edaya_web_design/lib/calendar.dart) and [Staff class timetable](../../apps/staff/lib/features/class_timetable/class_timetable_page.dart) | Supply localized labels, selected civil date, zone and authorized occurrences. Omit the view callback to keep Week fixed. Timed blocks, deadlines and read-only notices retain their distinct roles. Keep the agenda on compact screens. A drop can request a move draft. See the [calendar contract](../../apps/admin/design/calendar.md). |
| SchoolCalendarPage event cards | [Staff school calendar](../../apps/staff/lib/features/school_calendar/school_calendar_page.dart) | Use DeskPanel in a chronological list under localized month headings. Wrap both date tiles above the facts on narrow screens. Bind the menu to the original grouped event. |
| DeskCollectionToolbar, DeskQuickFilter, DeskFilterMenu, DeskFilterChoice, DeskFilterPanel, DeskCollectionMenu | [Web collection controls](../../packages/edaya_web_design/lib/collection_toolbar.dart) | The Staff app bar owns the title. Give the toolbar live search, at most one filter control, a conditional reset icon, one insight, at most one primary action and a three-dot menu for page and collection commands. Related lists can supply a section heading and an optional disclosure controlled by the feature. |
| DeskGridLayout, DeskGridCell, DeskGridSummary | Admin `lib/design/data_grid.dart` | Declare the ordered label and DeskField pairs once. Use the same widths for the breakpoint and resizing. Align cell insets, typography and counts in all directories and gallery examples. |
| DeskDataGrid | Admin `lib/design/data_grid.dart` | Use Syncfusion SfDataGrid by default for comparison tables. Use DeskDataGrid.directory for shared header geometry, sort markers, keyboard focus and stable row heights. The host supplies authorized data, columns and resize callbacks. |
| AdminGrid | `apps/admin/lib/shared/widgets/admin_grid.dart` | The activity, operations, tenant, operator, support and integration views supply typed sort values and permission-aware cells. Place list controls beside the column chooser. Align the first heading and count to the identity group, starting with the avatar when present. Use individual numeric sorts with leading indicators and trailing alignment. Check the content minima as well as the column count. Reserve expandedTools for content that belongs in the page flow. See Integrations and School Activities. Keep View and the secondary action menu bound to the original record after sorting. Freeze the first column, keep identity and authorized actions visible, omit Actions for a known read-only collection and label loaded-only sorting. |
| DeliveryChart | `apps/admin/lib/features/overview/delivery_chart.dart` | The overview supplies authorized daily counts. Use labelled series controls, distinct markers, gaps for unavailable outcomes and keyboard-accessible daily links with the same UTC bounds as point selection. |
| DateRangeDialog | `apps/admin/lib/shared/widgets/date_range.dart` | Notifications, background work and Admin Activity use the shared filter panel. Presets and manual dates update the draft. Filter applies the query and restarts loading. |
| Android app / notification icons | app `android/app/src/main/res/`; shared `features/push/push_notifications.dart` | Teacher v2 pairs its white adaptive foreground with primary blue; local notifications and FCM metadata use the monochrome `ic_stat_notification` small icon |
| CalendarWeekStrip | shared `lib/src/ui/` | Theme-aware day buttons, 48dp targets, full-date labels and selected semantics; scrolling at large text; optional `daySpacing` (default 0) preserves existing callers; localized week chevrons use caller callbacks |
| ResponsiveMetrics | shared `lib/src/ui/` | Wrap existing metric values by width/text scale; never compute domain totals |
| PersonAvatar | shared `lib/src/ui/` | Preserve names/initials/photo fallback and operational identity; both app wrappers use the shared authenticated download-grant loader, including pending student portraits. Rewrite local storage hosts for emulators; authenticate same-origin memory storage and never forward API credentials to external storage |
| Profile photo crop/upload | shared `lib/src/features/profile_photo/` | Camera/gallery fallback, rotate/export JPEG ≤ 1 MiB, named portrait commands |
| DataState | shared `lib/src/common/widgets/` | Existing ready/loading/empty/error signals and retry callback |
| AccountSheetBody / AccountProfileHeader | shared common/account widgets | Existing account/profile actions and semantics |
| ModalBottomSheetPage | shared `lib/src/common/models/` | Existing modal navigation, safe area and dismissal behavior |
| LoginPage | shared `lib/src/features/auth/` | Shared `PasswordlessLoginForm`: One contact field with automatic email/international-phone detection, WhatsApp first and explicit SMS fallback, a teacher-only eight-character quick-code option, TOTP and recovery; branded logo and existing session callbacks |
| Login language picker | shared `lib/src/features/auth/login_language_app_bar.dart` | Both signed-out screens show the current EN/FR language at the top right. The menu shows English and Français with flags and a checkmark on the active language. Selection updates the app-wide preference and preserves sign-in progress. |
| GuardianAppBar / TeacherAppBar | app `design/components/` (`PrototypeAppBar`) | Student/class/year context before decoration; current actions retained |
| SessionTile / TeacherSessionTile | app calendar widgets | Current title, subject, class, kind and time; same detail navigation |
| FeesSummaryCard / GradeSummaryCards | Guardian feature widgets | All totals and labels retained; responsive numeric presentation |
| ConversationMessageBubble | shared `features/messaging/` | Sent/received alignment, selectable body, author and localized date; profile kind + ID classification |
| InboxDeliveryTile | Guardian inbox widgets | Unread status, date, title and body with existing message route |
| AttendanceRowTile | Teacher session widgets | Neutral identity, semantic status label, same edit/record callback |
| MarkRowTile | Teacher evaluations widgets | Existing score and locked condition; edit disabled under the same rule |

Icon-only actions need localized semantic labels. Existing sheet and dialog close buttons use `MaterialLocalizations.of(context).closeButtonTooltip`; actions with another meaning, such as removing an item, retain their own specific label. Do not change callbacks or dismissal results to add a label.

Cover approved variants and default/selected/disabled/busy/error/empty states in current galleries. Add shared presentation only for demonstrated reuse; single-feature needs stay local. Record visual exceptions with rationale, affected components, owner, lifetime, alternatives and responsive/contrast evidence. Changes update tokens, specification, registry and current captures together.

## Marks correction surfaces

Submitted marks remain read-only in the teacher grading list. MarksCorrectionsPanel shows official versus proposed values and terminal review reasons, and opens a scoped batch proposal dialog. Published source marks cannot be selected. Correction requests and withdrawal run online only; author identity and scope are enforced by the backend. Draft outbox conflicts remain visible and must not replace submitted official values on screen.

`SurfaceCard` in both apps defaults to the active theme surface, keeping text and input contrast consistent in light and dark mode. Login canvases follow the same theme. Shared login guidance uses translated email-only or email/phone copy according to server capabilities.

## Account authentication

The shared `DevApiUrlSettings` picker appears below the live Guardian and Teacher sign-in forms when `PRODUCTION=false` and the web build has no API pin. CI passes `PIN_WEB_API=true` for web bundles, which hides the picker and keeps sign-in on the compiled origin. Local debug builds default to `false`. Profile and release builds default to `true`. TestFlight and Play internal staging builds explicitly set `false`, and public store builds set `true`. To exercise the staging behavior locally, run `flutter run --release --dart-define=PRODUCTION=false` from either app directory.

Saving or resetting the API persists the choice, clears the previous authentication challenge and terms acceptance, and reloads the selected API's terms and methods. The picker is disabled during a sign-in submission. Production always uses the compiled URL. Account settings additionally require debug mode.

School invitations target staff, teachers and guardians. Staff invitations, including pending school owners, open on the web. A guardian issues student access codes within Spark. The shared invitation screen opens outside the workspace shell from login, guardian waiting, and the live teacher’s Profile or empty Home. The recipient enters their invited email or phone and the code from one message. Review shows school, role and masked contact, then offers Create account and accept invitation under current terms or ordinary sign-in for existing accounts. Claims are transient across sign-in. Each newly verified invitation starts with unchecked terms, including a second invitation to the same contact. A retry or authenticator step for the same claim preserves consent to the same document and locale. The wrong portal names the intended app and leaves the invitation usable. After acceptance, retry workspace loading independently. The sign-in and waiting screens label this entry **I have an invitation** or **J’ai une invitation**. Code entry accepts a paste with or without the separator. Use localized field semantics and announce the review or inline error when the step changes. Keep actions at least 48 dp high and readable at 200% text scaling.

Shared `LoginPage` and `LoginController` implement automatic email/international-phone detection and validation in one login contact field, email/phone OTP, authenticator verification/enrollment, recovery-code replacement and one-time recovery-code display for both apps. `AccountSecurityPage` links/unlinks verified contacts and enrolls an optional authenticator. Identifier removal requires the shared confirmation dialog. Auth challenges and TOTP secrets remain transient controller/client state; only the completed opaque renewal credential is persisted by the existing session storage.

Before email verification the shared login form must not disclose Account existence. For a verified email without an Account, replace the OTP controls with a registration step. Explain the absence once. Offer Create account as the primary action only when the server permits it; otherwise give invitation guidance. Offer Use another email in either case. Creating an Account reuses the verified email and does not accept an invitation, grant a school role or bypass MFA. Preserve the pending invitation or existing app destination. Existing-account and authenticated contact-linking flows do not show registration.

Keep the registration proof in transient workflow memory. Email change, restart, departure or expiry requires fresh verification. Changed terms require fresh consent, not another OTP while the proof is valid. On an uncertain completion response check for an established session, then restart verification if none exists. A confirmed email send failure shows one inline contact-step error with the server retry time; a confirmed failed resend also clears the invalid code and challenge. Distinguish an unconfirmed network outcome and do not send automatically. Announce each error once; move focus to the new step and keep its actions reachable with large text and the keyboard open.

## Integration coverage maintenance

Feature changes must update their registered action scenarios and executable assertions in the same PR. Shared authentication components are exercised through their production forms and captured local delivery transport. Route inventory, action registration and successful execution are all required; reviewers verify that assertions establish the intended behavior. See [integration testing](../reference/integration-testing.md).

`OtpDeliveryControls` and `OtpDeliveryState` share server countdown, delivery guidance and explicit resend/SMS/retry actions between login and contact linking. The owning controller closes the timer and reactives with its route. Poll only on the visible active verification screen; clear the code text controller after each replacement.

`OtpDeliveryControls` shares the test-code panel for login and contact linking. Both apps discover test-code availability only in eligible debug builds. Teacher defaults to discovery in debug and Guardian opts in with `TEST_OTP_ACCESS=true`. **Enter test code** fetches the current challenge only on tap and fills the editable verification field. Verify remains explicit. Login and contact linking clear the filled code after replacement, expiry, completion, reset, departure, backgrounding or closure. Discard late responses after a challenge or manual input changes. Keep codes out of storage, telemetry and test artifacts.

Identity advertises phone availability. Until discovery succeeds with phone available, authentication and contact-linking forms display email-only labels, omit phone choices and country hints, and reject pasted phone identifiers locally with translated feedback. Discovery failures fail closed to email-only; phone controls return when availability is explicitly restored. Email OTP, authenticator verification/enrollment and recovery remain available.

## Teacher correction forms

Teacher correction forms show proposed editable fields and a single required correction reason. Grade corrections include score/designation/comment and homework deadline status; pending requests can be revised without withdrawing first. Attendance explanation belongs to the teacher and is separate from reviewed family justification. Initial attendance autosaves a private draft; Finish requires every student, and Mark remaining present preserves recorded absence/late statuses. An actual arrival has its own action during the active occurrence. Submitted records remain official until an independent decision. Published comments and validated logbooks use Request correction; editable drafts use Save. Incident facts/participants remain editable by their author until staff takeover or a formal decision; follow-ups append without approval.

Personal inboxes load all pages with their existing recipient and school scope before sorting newest first, so review notifications remain visible beyond the default entity page. Profile switches and sign-out continue to discard late responses.

## Conversation messaging

`MessagingInbox`, `ConversationPage` and route-scoped `ConversationController` share guardian/teacher conversation presentation and transactional command interactions. `ConversationNotificationNavigation` retains an in-memory pending push destination and selects its authorized school/profile before opening. Current message previews are merged with announcements; conversation delivery alerts never create duplicate rows. Draft text and retry identities remain scoped to account/profile, recipient and thread. Failed sends preserve drafts; conflicts show fresh activity before an explicit retry. French and English labels, busy/error/empty states, large text, keyboard-safe scrolling and localized semantics are required.

## Teacher signature profile extension

`AccountProfilePage.profileActions` is an optional presentation slot for app-owned profile actions. Teacher Profile uses it to open the local `TeacherSignaturePage`; guardian Profile has no signature action. `TeacherSignatureController` follows the route-scoped Levit lifecycle. The signature editor uses the existing buttons, dialogs, busy indicators, EDAYA tokens and localization, with a white paper preview for dark signature ink. It stays in `apps/teacher/lib/features/signature` because no other product uses this flow.

Both portals use the shared school notification settings screen from the account profile. Show the effective contact and its source per school profile, with independent email, phone and push switches. A custom contact takes effect after verification. Show the saved phone method and its availability, including the school default. Below the push switch, a **Notification language** / **Langue des notifications** radio group stores one account-wide language for school messages: School default, Français or English. It loads from and saves immediately to the Identity notification-language routes through `AuthClient`, keeps the previous choice and shows the page's inline error on failure, and is shown only after it loads. Preference writes no longer carry the app display language; contact verification still sends it as the verification message language. Account security owns the choice between multiple verified sign-in contacts. The shared invitation screen displays the addressed phone or email and keeps the invitation across sign-in.

### Conversation message bubbles

`ConversationMessageBubble` is shared by Guardian and Teacher. `isOutgoingConversationMessage` matches both `authorKind` and `authorId` to the active profile; names never determine direction. Sent messages align right using `primaryContainer/onPrimaryContainer`, received left using `surface/onSurface`, with token surface radii and spacing. Keep authors (including the school staff prefix), selectable multiline bodies and smaller dates at the bottom. Dates use existing short-date/time preferences and timezone conversion. Localized semantic descriptions identify sent/received, author and timestamp without suggesting delivery/read receipts.

Limit width to 90% below 600 logical pixels of available space, 75% above, capped at 560. At 200% text scale allow all available width up to the cap. Wrap long words/URLs, retain complete 10,000-character messages and chronological reading order. Composer, paging, polling, drafts and command behavior are unchanged. `conversation_message_bubble_test.dart` is the current screenshot fixture for both profiles, FR/EN, light/dark, compact/wide and 200% text; set `EDAYA_MESSAGE_CAPTURES` to save PNGs when running it.


## Grading policy readers

`GradingPolicyView` and `gradingAverage` own shared numeric/mention display rules. Use full-precision calculated values with existing coefficients; round or truncate only the displayed result. Never normalize mention points into percentages. Suppress provisional averages when the policy is updating or input revisions differ. Legacy numeric records retain existing normalization.

Teacher entry and corrections select stable mention IDs for mention-first policies and include the displayed grading revision in commands and offline payloads. Numeric editors retain the original decimal input. Guardian report views use captured published grading metadata and do not display revised drafts. No mobile scale editor is introduced.

Continuous grading policies match the greatest minimum threshold at or below the rounded value; the final interval includes the scale maximum. Empty scales, non-finite values and values outside the scale return no mention. Legacy captured scales continue to use closed upper bounds and preserve gaps. The server supplies derived upper bounds for older readers; policy/report snapshots remain immutable when the reusable catalog changes.

School profile selection displays the server-provided persisted short name. Changing the full school name must not change this label; older responses without a short name retain the full-name fallback.

The shared account profile editor permits an empty first name for guardian profiles with a nonblank last name. Teacher/staff name requirements remain unchanged. Saving contact changes must preserve a guardian’s single-token name.

## Subject participation

Guardian consumers resolve subject participation for the selected child. Shared family scopes may include siblings with different optional choices: never infer child participation from a class-wide list. Use the student timetable endpoint across historical placements and the shared `StudentSubjectParticipation` Annual/period selection helper for curriculum, homework and progress. Teacher attendance and marks use authoritative backend rosters and retain existing offline revision conflicts. Enrollment management is staff-web-only.

Selected-child subject consumers must discard stale asynchronous responses after a child, class, year or timetable range change, and on controller disposal. Timetable, curriculum and lesson-detail controllers clear the previous child’s subject data while loading the new context.

Current eligibility excludes soft-deleted selections and honors each period's activation and calendar bounds. Guardian lesson details use the child-specific timetable to retain saved historical access without leaking a sibling's subjects. Marks and report readers retain saved results independently of current selection. Teacher sheets include retained marks and attendance draft entries; stale offline versions must refresh before retry. No mobile enrollment management or restoration controls are introduced.

## Authentication terms

Both teacher and guardian login screens use `TermsAcceptance` inside `PasswordlessLoginForm`. `LoginController` owns route-local loading, retry and checkbox state; `TermsAcceptance` owns the transient terms dialog. The document comes from the identity terms endpoint in the active FR/EN locale. When enforcement is enabled, an unchecked checkbox and handler validation block sending the code until accepted; opening the terms dialog is optional. Its bottom Accept action closes the dialog and checks the box without sending a code. Close, Back and outside dismissal preserve the prior checkbox value. Acceptance applies only to the displayed document and login identity. Loading failures block fresh sign-ins with a localized retry action. The dialog scrolls independently of the unchanged login form, keeps its bottom actions reachable, and preserves 48dp targets, theme colors and large text.

Changing the identifier, restarting authentication or changing the document/locale clears acceptance. OTP retries, SMS fallback, MFA and recovery retain the server-pinned document; only completed authentication saves one durable receipt per account/version. Existing sessions and authenticated linking/enrollment do not acquire new acceptance. Draft previews are labeled and unavailable in production.

## Guardian profile contacts

The guardian profile shows the main phone, alternative phone and email with read-only identity names. The school notification settings screen owns delivery preferences and verified business contacts. A guardian can select the alternative phone and verify it for school notifications. Ordinary profile edits preserve the selected business destinations, independent channel switches and sign-in identifiers. Both screens preserve failed drafts and guard dismissal while saving.

### Flat report modules

Guardian report sections render published snapshot names, module weighting mode/effective weight, subject coefficients and captured grades. Modules have only subject children; ungrouped subjects remain root rows. Categories do not define result grouping. Teacher comment controls keep subject/homeroom permissions and stable `module:` / `subject:` identities. Local comment drafts carry format version 2 and the base report version; a changed report requires refresh before restoration. No template selector or mobile module administration is provided.

## Teacher v2 component variants

The copy uses app-local `WorkspaceShell` for full-page destinations, `WorkspaceSheet` and `RecordSheetPage` for routed bottom sheets, and `ClassSections` for the selected class. These reuse Flutter Material with the existing EDAYA theme. `MarksCorrectionsPanel` in the copy keeps revision editing in the current sheet and displays active proposals with official marks. `NewRecordForm` preserves composed text on failed sends and retains the incident ID and successful pupil associations on partial failure. Home’s role-dependent tiles use the same size within each viewport and grow with text scaling. Teaching tiles appear under Enseignement and class activities under Vie en classe. WorkspaceShell displays a 68 dp profile button with the same account portrait in every school. The teacher profile and contact sheet use the same image. For accounts with only school portraits, use the first available portrait in stable school ID and actor ID order, and request the attachment with its owning teacher grant. Show the account icon when no portrait is available. Message and incident forms filter their authorized pupil choices by name and keep selected pupils visible.

Teacher v2's `SurfaceCard` wraps its tappable content in an internal InkWell with button semantics, preserving focus, hover and press feedback on the actual surface. Home tiles use this component instead of outlined buttons. Selected-class surfaces and daily-work cards share its existing fill, radius and shadow. The `ClassContextPicker` has school headings and selectable class–subject leaves, including titulaire badges. It exposes only authorized teacher assignments and displays the automatically resolved published year as text, with loading/error feedback while switching. A class-only titulaire leaf exists only without a subject assignment. `TeacherGradebookPage` combines period/result selectors, an accessible creation action, server-calculated pupil averages and a fixed save/submission panel for draft evaluations only. The average sheet changes content to the existing subject-comment editor; Bulletins uses the general-comment editor.

Teacher v2 opts into `CalendarWeekStrip.daySpacing = 4` and both week callbacks. Its Agenda is the current example of this variant; the shared calendar accessibility fixture covers the spaced strip in light/dark themes and enlarged text.

Teacher v2 Agenda places completion reminders on a wrapping text line below the session time, leaving the trailing chevron unobstructed when the full localized logbook name is displayed.

Teacher v2 uses a 1168 dp page limit and aligns the labeled Home profile action with the assignment card. `WorkspaceColumns` keeps the same field elements across width changes. Sections wrap below 840 dp of available content width or with enlarged text, and each side retains at least 320 dp. `ResponsiveRosterTile` and `ComparisonRow` align record fields at medium widths. Attendance keeps one scrollable roster with its controls beside it when space permits. Regular record sheets are capped at 640 dp, with up to 960 dp for reports, summaries, communication forms, incidents and lesson work.

Teacher v2 uses one roll-call roster and pupil-photo view for daily and lesson attendance. The list is the only submission surface. Session details use full-page attendance and logbook tabs, with the logbook editor in a single routed sheet.

The teacher v2 attendance roster and pupil-details sheet share an animated choice-chip picker. Présent, Absent and Retard use green, red and orange selected fills, a checkmark and a visible label. Unmarked roster rows leave both chips unselected without a status subtitle or reserved blank line beneath the pupil’s name. Roster chips show each tap immediately and save changes in order. Keep other pupil controls active and hold their row positions while a draft saves; a rejected change restores the affected pupil’s previous value. Detail chips commit with their form. Keep One pupil at a time, Mark remaining present and Finish roll call together in the Actions sheet below 600dp, or a wrapping action row at larger widths. On wide landscape tablets these controls occupy the left panel. Show local save status and direct unresolved conflicts to My profile.

Teacher v2's `GradebookMarksView` renders stable inline `DraftMarkRow` inputs with explicit batch saving and one footer. Its assessment-scoped `LiveMarksController` keeps raw local entries separate from confirmed or queued results. Save-before-leave guards cover selectors, context switching, route exit and browser-history changes to the assessment query. `PupilMarkCorrectionSheet` replaces the class-wide correction form in the gradebook; official values stay visible and only the selected pupil is changed. Named request IDs and revisions preserve retry safety. Shared mark outbox entries accept either legacy single-result payloads or batch `results` payloads; both teacher apps can restore them.

Draft and submitted evaluation rows share the same full-width card, name/result/action columns and responsive wrapping. Submitted results use a plain text label and the same three-dot menu as draft rows, with the individual edit action inside the menu; pending proposals remain beside their result. Show the official-state heading once above the roster and omit routine missing-entry subtitles beneath pupil names. Validation errors and synchronization notices remain visible when needed.

## Guardian v2 workspace components

`apps/guardian` follows [Guardian v2 workspace](guardian-v2-workspace-spec.md). `WorkspaceShell` owns page chrome; `ChildContextCard` and `ChildPicker` provide the selected child. `ChildWorkspace` owns captured request headers and child-specific page lifetimes. `ArchiveWorkspace` resolves authorized legacy year URLs through the global pupil context; it does not create an independent archive scope. `GuardianSheetPage` provides routed Close sheets. `SurfaceCard` supplies a clipped Material/InkWell target with semantic theme colors. Period modules and expandable marks reuse `ExpansionTile`; published values use the shared grading formatter. The original Guardian shell primitives retain their original app scope.

Guardian v2's Home watch runs inside its layout builder and subscribes to menu highlights before deferred grid builds. Session, logbook and charge detail bodies retain their record headings when `PrototypeDetailScaffold` delegates chrome to the workspace. Routed sheet titles identify the destination; message-sheet dismissal refreshes the owning inbox.

## Offline demo controls

On Android and iOS, `DemoButton` offers **Try demo** on the signed-out Guardian and Teacher screens. In the demo, Account uses the same control for **Exit demo**. The confirmation explains that exit clears the device’s demo changes. Cancel returns to the current screen.

`DemoFrame` displays the localized demo label and the sample school date above the navigator, including detail views and sheets. Conversation details scroll with the messages so the reply field fits above the keyboard. The current examples are Guardian Home for Amina Koné and Teacher Home for Aminata Traoré on 10 November 2026. The native journeys in each app’s `integration_test/offline_demo_test.dart` exercise these controls.

## Compact feature navigation

| Component | Current example | Contract |
|---|---|---|
| `WorkspacePageHeading` | Both feature shells | 18sp token title, remaining width for the picker, stacked on phones with enlarged text; Home keeps its original header |
| `WorkspaceTabs` | Agenda, Progress, Messages | Route query selects the tab; initially the first tab; keep mounted panel state and scroll; scrollable labels at enlarged text |
| `SessionHistoryPanel` | Both Agenda History tabs | Authorized date-window reads, newest first, pull-to-refresh, Load older, year boundary, stale-response protection; explicit missing attendance and daily records |
| `ChildPicker` | Guardian Children | School headings, independent pupil cards, enrollment-year-only expansion with Apply; no chevron for one year |

Below 600dp, `FeatureActionBar` displays a labeled floating command or opens the Actions sheet for multiple commands. Each active tab owns its actions. Teacher attendance, logbook, evaluations, incidents, Conversations and the guardian fees overview use this pattern. On wider screens commands remain inline. Selected records own their menus. Keep editor, picker and questionnaire controls with their forms.

Attendance displays the pupil and details control above two centered, wrapping labeled status choices. A submitted roster shows the official status and opens corrections from the pupil menu. Reconnection and resume replay eligible attendance drafts for the active identity. An unresolved conflict links directly to My profile.

Teacher and Guardian use `GradeRecordRow` for official mark lists. The pupil, subject or evaluation name occupies the first line. The second line combines the official mark, localized ordinal rank and school appreciation, for example **16,00/20 · 1er/3 · Très bien**. Long text wraps. Screen readers receive the full rank phrase. Both the row and its centered 48 dp menu open details. Authorized record actions appear in the menu. Written comments, notes and pending corrections remain independent. Published report subjects retain their captured rank and wording. Only scored, comparable results participate; ties at reporting precision use competition ranking.

Teacher Progress uses Chapters / Logbook. Evaluations keeps its period picker visible and scrolls the assessment chooser with the roster. Draft Save and Submit remain in the footer. Conversations and Notifications retain independent state and pull-to-refresh.

### Discoverability check with teachers and guardians

On a phone, give participants each task from its starting page without naming the control. Use a demo or test school. Use separate records for each attempt so previous edits do not suggest a path.

| Starting page | Task prompt | Observe |
|---|---|---|
| Teacher, incomplete lesson register | One pupil is absent. Record the rest as present and finish the register. | First tap, time to completion, confirmed submission, preservation of the absence |
| Teacher, register with a queued conflict | Find what is preventing completion and open the place where you can resolve it. | Whether the teacher finds the explanation and My profile without help |
| Teacher, submitted evaluation | Request a correction to one pupil’s result and explain your reason. | Whether the teacher finds the pupil menu and can distinguish the official mark from the proposal |
| Guardian, Conversations | Send the school a new question, then return to Notifications. | Whether the guardian finds composition on the first tab and can recover the original list |
| Guardian, Results | Find the child’s rank in one evaluation, explain the appreciation, then find the published report download. | Identification of the participant count, scale wording and selected report menu |
| Guardian, Fees | Find the account statement and the invoice for one charge. | Whether the guardian distinguishes the overview command from the individual document |

Record unaided completion, wrong turns and requests for help on each version. Alternate which version participants see first. Report teacher and guardian outcomes separately alongside observed accessibility issues.

## Family feedback and grade entry

Guardian shows progress for the verified child and opens a separate questionnaire for each eligible class-subject target. Teacher reads published results for the active assignment. Use snapshot labels and the server's suppression flags for each question and target. Report cards display the localized overall average with the reported numerical precision, maximum and appreciation band. Grade entry accepts numerical scores, absence and exemption. Reviewing a retired mention keeps the official grade visible and prompts for a replacement. Saving another pupil leaves the rejected entry available for review. A replacement save persists the new write and the remaining rejected rows together.

The Guardian campaign page displays the campaign name and target progress. Selecting a target opens the standard questionnaire sheet with Close. An unsuccessful submission keeps the answers and shows an inline retry. The receipt distinguishes a newly recorded response from a previously completed slot even when the progress refresh fails. Teacher results show loading during a request, an error with Retry on failure, and the empty message after a successful empty response.

## Runtime school policy

Live portrait workflows obtain the effective school byte limit before crop/encoding and recheck before requesting an upload. Failed policy reads stop the workflow with existing retry feedback; they never fall back to a compiled environment limit. Profile or pupil changes discard late responses. The server rechecks completion and publication. Offline demo portraits keep their fixed preview limit.

Teacher quick-code entry is offered only when method discovery explicitly allows it; school-specific restrictions are checked when the code is submitted and on subsequent protected requests. Standard Account sign-in remains available. School creation and ownership invitations are web workflows and show the existing web-only invitation guidance in mobile.
